<?php
/**
 * Plugin Name: IQ Training App
 * Description: Learner API for the IQ Training mobile app (sign in, courses, progress, mark complete, certificates) and app mode for pages the app opens.
 * Version: 1.0.4
 * Requires PHP: 7.4
 * Author: Mirshad Rahman
 *
 * Everything is read from and written to LearnDash through its own PHP
 * functions, so the app and the website always show the same progress.
 * Routes live under /wp-json/iq-app/v1/ and are never cached.
 */

if ( ! defined( 'ABSPATH' ) ) {
	exit;
}

define( 'IQAPP_VERSION', '1.0.4' );
define( 'IQAPP_NS', 'iq-app/v1' );
define( 'IQAPP_TOKEN_DAYS', 180 );

require_once __DIR__ . '/app-mode.php';

/* -------------------------------------------------------------------------
 * Tokens
 *
 * Token = "<user id>.<40 random chars>". Only an HMAC of the random part is
 * stored, in user meta _iq_app_tokens. The app sends it in the X-IQ-Token
 * header (Hostinger/LiteSpeed can strip Authorization; Bearer is accepted too).
 * ---------------------------------------------------------------------- */

function iqapp_hash( $secret ) {
	return hash_hmac( 'sha256', $secret, wp_salt( 'auth' ) );
}

function iqapp_issue_token( $user_id, $device ) {
	$secret = wp_generate_password( 40, false, false );
	$tokens = get_user_meta( $user_id, '_iq_app_tokens', true );
	$tokens = is_array( $tokens ) ? $tokens : array();
	// Keep the newest 9 devices, plus this one.
	uasort(
		$tokens,
		function ( $a, $b ) {
			return (int) $b['used'] - (int) $a['used'];
		}
	);
	$tokens = array_slice( $tokens, 0, 9, true );
	$tokens[ iqapp_hash( $secret ) ] = array(
		'created' => time(),
		'used'    => time(),
		'device'  => substr( sanitize_text_field( (string) $device ), 0, 80 ),
	);
	update_user_meta( $user_id, '_iq_app_tokens', $tokens );
	return $user_id . '.' . $secret;
}

/** Returns array( user_id, hash ) for a valid token, or null. */
function iqapp_check_token( $token ) {
	if ( ! is_string( $token ) || ! preg_match( '/^(\d+)\.([A-Za-z0-9]{40})$/', $token, $m ) ) {
		return null;
	}
	$user_id = (int) $m[1];
	$tokens  = get_user_meta( $user_id, '_iq_app_tokens', true );
	if ( ! is_array( $tokens ) ) {
		return null;
	}
	$hash = iqapp_hash( $m[2] );
	foreach ( $tokens as $stored => $info ) {
		if ( hash_equals( (string) $stored, $hash ) ) {
			if ( (int) $info['created'] < time() - IQAPP_TOKEN_DAYS * DAY_IN_SECONDS ) {
				return null;
			}
			// Touch at most once an hour.
			if ( (int) $info['used'] < time() - HOUR_IN_SECONDS ) {
				$tokens[ $stored ]['used'] = time();
				update_user_meta( $user_id, '_iq_app_tokens', $tokens );
			}
			return array( $user_id, $stored );
		}
	}
	return null;
}

function iqapp_request_token() {
	if ( ! empty( $_SERVER['HTTP_X_IQ_TOKEN'] ) ) {
		return trim( wp_unslash( $_SERVER['HTTP_X_IQ_TOKEN'] ) ); // phpcs:ignore
	}
	foreach ( array( 'HTTP_AUTHORIZATION', 'REDIRECT_HTTP_AUTHORIZATION' ) as $key ) {
		if ( ! empty( $_SERVER[ $key ] ) && 0 === stripos( $_SERVER[ $key ], 'Bearer ' ) ) { // phpcs:ignore
			return trim( substr( wp_unslash( $_SERVER[ $key ] ), 7 ) ); // phpcs:ignore
		}
	}
	return '';
}

function iqapp_is_api_request() {
	$uri = isset( $_SERVER['REQUEST_URI'] ) ? (string) $_SERVER['REQUEST_URI'] : ''; // phpcs:ignore
	return false !== strpos( $uri, '/wp-json/' . IQAPP_NS ) || false !== strpos( $uri, 'rest_route=/' . IQAPP_NS );
}

/** Sign the request in from the token, for this plugin's routes only. */
add_filter(
	'determine_current_user',
	function ( $user_id ) {
		if ( ! iqapp_is_api_request() ) {
			return $user_id;
		}
		$token = iqapp_request_token();
		if ( '' === $token ) {
			return $user_id;
		}
		$found = iqapp_check_token( $token );
		return $found ? $found[0] : 0;
	},
	30
);

/** Our routes use the token, not cookies, so skip the cookie nonce check. */
add_filter(
	'rest_authentication_errors',
	function ( $result ) {
		if ( iqapp_is_api_request() && '' !== iqapp_request_token() ) {
			return true === $result ? $result : null;
		}
		return $result;
	},
	200
);

/** Signing out everywhere: a password change removes every app token. */
add_action(
	'after_password_reset',
	function ( $user ) {
		delete_user_meta( $user->ID, '_iq_app_tokens' );
	}
);
add_action(
	'profile_update',
	function ( $user_id, $old ) {
		$new = get_userdata( $user_id );
		if ( $new && $old && $new->user_pass !== $old->user_pass ) {
			delete_user_meta( $user_id, '_iq_app_tokens' );
		}
	},
	10,
	2
);

/* -------------------------------------------------------------------------
 * No caching, ever, for the app's routes.
 * ---------------------------------------------------------------------- */

add_filter(
	'rest_pre_dispatch',
	function ( $result, $server, $request ) {
		if ( 0 === strpos( $request->get_route(), '/' . IQAPP_NS ) ) {
			do_action( 'litespeed_control_set_nocache', 'IQ Training app API' );
			if ( ! defined( 'DONOTCACHEPAGE' ) ) {
				define( 'DONOTCACHEPAGE', true );
			}
		}
		return $result;
	},
	10,
	3
);

add_filter(
	'rest_post_dispatch',
	function ( $response, $server, $request ) {
		if ( 0 === strpos( $request->get_route(), '/' . IQAPP_NS ) && $response instanceof WP_REST_Response ) {
			$response->header( 'Cache-Control', 'no-store, private, max-age=0' );
			$response->header( 'X-LiteSpeed-Cache-Control', 'no-cache' );
		}
		return $response;
	},
	10,
	3
);

/* -------------------------------------------------------------------------
 * Helpers
 * ---------------------------------------------------------------------- */

function iqapp_err( $code, $message, $status ) {
	return new WP_Error( $code, $message, array( 'status' => $status ) );
}

function iqapp_must_login() {
	return is_user_logged_in() ? true : iqapp_err( 'iqapp_signed_out', 'Please sign in again.', 401 );
}

function iqapp_ld_ready() {
	return function_exists( 'learndash_user_get_enrolled_courses' );
}

function iqapp_thumb( $post_id, $size = 'medium_large' ) {
	$url = get_the_post_thumbnail_url( $post_id, $size );
	return $url ? $url : null;
}

function iqapp_title( $post_id ) {
	return html_entity_decode( wp_strip_all_tags( get_the_title( $post_id ) ), ENT_QUOTES, 'UTF-8' );
}

function iqapp_type( $post_type ) {
	$map = array(
		'sfwd-lessons' => 'lesson',
		'sfwd-topic'   => 'topic',
		'sfwd-quiz'    => 'quiz',
	);
	return isset( $map[ $post_type ] ) ? $map[ $post_type ] : 'step';
}

function iqapp_user_payload( $user ) {
	$first = (string) $user->first_name;
	$last  = (string) $user->last_name;
	$name  = trim( $first . ' ' . $last );
	if ( '' === $name ) {
		$name = $user->display_name;
	}
	$parts    = preg_split( '/\s+/', $name );
	$initials = strtoupper( substr( $parts[0], 0, 1 ) . ( count( $parts ) > 1 ? substr( end( $parts ), 0, 1 ) : '' ) );
	return array(
		'id'              => (int) $user->ID,
		'name'            => $name,
		'first_name'      => '' !== $first ? $first : $name,
		'email'           => $user->user_email,
		'initials'        => $initials,
		'read_aloud'      => '1' === (string) get_user_meta( $user->ID, 'iq_tts_enabled', true ),
		'is_group_leader' => function_exists( 'learndash_is_group_leader_user' ) && learndash_is_group_leader_user( $user->ID ),
	);
}

/** Last time the learner did anything in a course (LearnDash activity table). */
function iqapp_last_active( $user_id, $course_id ) {
	global $wpdb;
	if ( ! class_exists( 'LDLMS_DB' ) ) {
		return null;
	}
	$table = LDLMS_DB::get_table_name( 'user_activity' );
	$ts    = $wpdb->get_var( // phpcs:ignore
		$wpdb->prepare(
			"SELECT MAX(GREATEST(COALESCE(activity_updated,0),COALESCE(activity_started,0),COALESCE(activity_completed,0))) FROM {$table} WHERE user_id = %d AND course_id = %d", // phpcs:ignore
			$user_id,
			$course_id
		)
	);
	return $ts ? (int) $ts : null;
}

function iqapp_course_summary( $user_id, $course_id ) {
	$progress = learndash_course_progress(
		array(
			'user_id'   => $user_id,
			'course_id' => $course_id,
			'array'     => true,
		)
	);
	$status   = function_exists( 'learndash_course_status' ) ? (string) learndash_course_status( $course_id, $user_id, true ) : '';
	$status   = str_replace( '-', '_', $status );
	if ( ! in_array( $status, array( 'not_started', 'in_progress', 'completed' ), true ) ) {
		$status = ( ! empty( $progress['percentage'] ) ) ? 'in_progress' : 'not_started';
	}
	$resume = 0;
	if ( 'completed' !== $status && function_exists( 'learndash_user_progress_get_first_incomplete_step' ) ) {
		$resume = (int) learndash_user_progress_get_first_incomplete_step( $user_id, $course_id );
	}
	$completed_at = function_exists( 'learndash_user_get_course_completed_date' ) ? (int) learndash_user_get_course_completed_date( $user_id, $course_id ) : 0;
	return array(
		'id'             => (int) $course_id,
		'title'          => iqapp_title( $course_id ),
		'image'          => iqapp_thumb( $course_id ),
		'status'         => $status,
		'percentage'     => isset( $progress['percentage'] ) ? (int) $progress['percentage'] : 0,
		'completed'      => isset( $progress['completed'] ) ? (int) $progress['completed'] : 0,
		'total'          => isset( $progress['total'] ) ? (int) $progress['total'] : 0,
		'last_active'    => iqapp_last_active( $user_id, $course_id ),
		'completed_at'   => $completed_at ? $completed_at : null,
		'resume_step_id' => $resume ? $resume : null,
		'resume_title'   => $resume ? iqapp_title( $resume ) : null,
		'resume_type'    => $resume ? iqapp_type( get_post_type( $resume ) ) : null,
	);
}

function iqapp_is_complete( $user_id, $step_id, $course_id ) {
	switch ( get_post_type( $step_id ) ) {
		case 'sfwd-lessons':
			return (bool) learndash_is_lesson_complete( $user_id, $step_id, $course_id );
		case 'sfwd-topic':
			return (bool) learndash_is_topic_complete( $user_id, $step_id, $course_id );
		case 'sfwd-quiz':
			return (bool) learndash_is_quiz_complete( $user_id, $step_id, $course_id );
	}
	return false;
}

function iqapp_children( $course_id, $parent_id, $type ) {
	if ( function_exists( 'learndash_course_get_children_of_step' ) ) {
		return array_map( 'intval', (array) learndash_course_get_children_of_step( $course_id, $parent_id, $type ) );
	}
	return array();
}

/**
 * The course outline for a learner: lessons with their topics and quizzes,
 * then the final quizzes, plus a flat list in LearnDash order (used for
 * previous/next and access checks).
 *
 * Locking follows LearnDash's linear progression: a lesson opens once every
 * earlier lesson is complete; inside a lesson each topic/quiz opens once the
 * one before it is complete; final quizzes open once all lessons are done.
 * Drip-fed lessons (and their topics) stay locked until their date.
 */
function iqapp_outline( $user_id, $course_id, $fresh = false ) {
	static $cache = array();
	$key          = $user_id . ':' . $course_id;
	if ( $fresh || ! isset( $cache[ $key ] ) ) {
		$cache[ $key ] = iqapp_outline_build( $user_id, $course_id );
	}
	return $cache[ $key ];
}

function iqapp_outline_build( $user_id, $course_id ) {
	$linear = function_exists( 'learndash_lesson_progression_enabled' ) && learndash_lesson_progression_enabled( $course_id );
	$flat   = array();

	$make = function ( $step_id, $locked, $drip_from ) use ( $user_id, $course_id, &$flat ) {
		$dripping = $drip_from && $drip_from > time();
		$node     = array(
			'id'             => (int) $step_id,
			'type'           => iqapp_type( get_post_type( $step_id ) ),
			'title'          => iqapp_title( $step_id ),
			'complete'       => iqapp_is_complete( $user_id, $step_id, $course_id ),
			'locked'         => (bool) ( $locked || $dripping ),
			'available_from' => $dripping ? (int) $drip_from : null,
		);
		$flat[]   = $node;
		return $node;
	};

	$tree       = array();
	$prior_done = true; // every earlier lesson complete
	foreach ( iqapp_children( $course_id, $course_id, 'sfwd-lessons' ) as $lesson_id ) {
		$drip   = function_exists( 'ld_lesson_access_from' ) ? (int) ld_lesson_access_from( $lesson_id, $user_id, $course_id ) : 0;
		$lesson = $make( $lesson_id, $linear && ! $prior_done, $drip );

		$children = array();
		foreach ( iqapp_children( $course_id, $lesson_id, 'sfwd-topic' ) as $topic_id ) {
			$children[] = $topic_id;
			foreach ( iqapp_children( $course_id, $topic_id, 'sfwd-quiz' ) as $quiz_id ) {
				$children[] = $quiz_id;
			}
		}
		foreach ( iqapp_children( $course_id, $lesson_id, 'sfwd-quiz' ) as $quiz_id ) {
			$children[] = $quiz_id;
		}

		$lesson['children'] = array();
		$inner_open         = ! $lesson['locked'];
		foreach ( $children as $child_id ) {
			$node                 = $make( $child_id, $linear && ! $inner_open, $drip );
			$lesson['children'][] = $node;
			if ( ! $node['complete'] ) {
				$inner_open = false;
			}
		}
		if ( ! $lesson['complete'] ) {
			$prior_done = false;
		}
		$tree[] = $lesson;
	}

	$finals = array();
	foreach ( iqapp_children( $course_id, $course_id, 'sfwd-quiz' ) as $quiz_id ) {
		$finals[] = $make( $quiz_id, $linear && ! $prior_done, 0 );
	}

	return array(
		'lessons' => $tree,
		'quizzes' => $finals,
		'flat'    => $flat,
		'linear'  => $linear,
	);
}

function iqapp_can_open_course( $user_id, $course_id ) {
	if ( 'sfwd-courses' !== get_post_type( $course_id ) ) {
		return false;
	}
	return function_exists( 'sfwd_lms_has_access' ) && sfwd_lms_has_access( $course_id, $user_id );
}

/** Finds a step in a course outline, with its neighbours. */
function iqapp_find_step( $outline, $step_id ) {
	$flat = $outline['flat'];
	foreach ( $flat as $i => $node ) {
		if ( (int) $node['id'] === (int) $step_id ) {
			return array(
				'node' => $node,
				'prev' => $i > 0 ? $flat[ $i - 1 ] : null,
				'next' => isset( $flat[ $i + 1 ] ) ? $flat[ $i + 1 ] : null,
				'pos'  => $i + 1,
			);
		}
	}
	return null;
}

/** Lesson/topic HTML without the theme, LearnDash navigation or other wrappers. */
function iqapp_step_html( $step_id ) {
	$post = get_post( $step_id );
	if ( ! $post ) {
		return '';
	}
	$raw  = (string) $post->post_content;
	$html = has_blocks( $raw ) ? do_blocks( $raw ) : wpautop( $raw );
	// LearnDash's own listing/progress shortcodes are shown natively by the app.
	$html = preg_replace( '/\[(ld_|learndash_|course_content|lesson_mark_complete|ld_navigation)[^\]]*\]/', '', $html );
	$html = do_shortcode( shortcode_unautop( $html ) );
	$html = wptexturize( $html );
	return trim( iqapp_fix_images( $html ) );
}

/**
 * Makes lesson images load in the app: real address instead of a lazy-load
 * placeholder, https for this site's own files, and no srcset (its sizes can
 * point at files that don't exist).
 */
function iqapp_fix_images( $html ) {
	$html = preg_replace_callback(
		'/<img\b[^>]*>/i',
		function ( $m ) {
			$tag = $m[0];
			foreach ( array( 'data-lazy-src', 'data-src', 'data-original' ) as $attr ) {
				if ( preg_match( '/\s' . $attr . '=(["\'])(.*?)\1/i', $tag, $lazy ) && '' !== trim( $lazy[2] ) ) {
					$tag = preg_replace( '/\ssrc=(["\']).*?\1/i', '', $tag );
					$tag = preg_replace( '/^<img\b/i', '<img src="' . esc_url( $lazy[2] ) . '"', $tag );
					break;
				}
			}
			$tag = preg_replace( '/\s(data-lazy-srcset|data-srcset|srcset|sizes|data-lazy-sizes)=(["\']).*?\2/i', '', $tag );
			$tag = preg_replace( '/\sloading=(["\']).*?\1/i', '', $tag );
			return $tag;
		},
		$html
	);
	$host = wp_parse_url( home_url(), PHP_URL_HOST );
	$html = str_replace( array( 'http://' . $host, 'http://www.' . $host ), array( 'https://' . $host, 'https://' . $host ), $html );
	// Relative /wp-content/... addresses.
	$html = preg_replace( '/(src|href)=(["\'])\/(?!\/)/i', '$1=$2' . untrailingslashit( home_url() ) . '/', $html );
	return $html;
}

function iqapp_audio_url( $step_id ) {
	$meta = get_post_meta( $step_id, '_iq_tts_audio', true );
	if ( ! is_array( $meta ) || empty( $meta['file'] ) ) {
		return null;
	}
	$up   = wp_upload_dir();
	$file = basename( (string) $meta['file'] );
	if ( ! file_exists( trailingslashit( $up['basedir'] ) . 'iq-tts/' . $file ) ) {
		return null;
	}
	return trailingslashit( $up['baseurl'] ) . 'iq-tts/' . rawurlencode( $file );
}

function iqapp_minutes( $html ) {
	$words = str_word_count( wp_strip_all_tags( $html ) );
	return $words ? max( 1, (int) round( $words / 200 ) ) : null;
}

/** Path (with query) on this site, or '' when the URL is not ours. */
function iqapp_site_path( $url ) {
	$home = wp_parse_url( home_url() );
	$u    = wp_parse_url( $url );
	if ( empty( $u['host'] ) || strtolower( $u['host'] ) !== strtolower( $home['host'] ) ) {
		return '';
	}
	$path = isset( $u['path'] ) ? $u['path'] : '/';
	return $path . ( isset( $u['query'] ) ? '?' . $u['query'] : '' );
}

/* -------------------------------------------------------------------------
 * Web sign-in for pages the app opens in its web view (quizzes, certificate
 * PDF, printed-certificate order, help). The app asks for a one-time code
 * (2 minutes, single use) and opens /?iq_app_sso=CODE; the site sets the
 * normal login cookie and redirects to the page.
 * ---------------------------------------------------------------------- */

function iqapp_clean_path( $path ) {
	$path = (string) $path;
	if ( '' === $path || '/' !== $path[0] || 0 === strpos( $path, '//' ) || false !== strpos( $path, '\\' ) ) {
		return '/user-dashboard/dashboard/';
	}
	return $path;
}

add_action(
	'init',
	function () {
		if ( empty( $_GET['iq_app_sso'] ) ) { // phpcs:ignore
			return;
		}
		$code = preg_replace( '/[^A-Za-z0-9]/', '', (string) wp_unslash( $_GET['iq_app_sso'] ) ); // phpcs:ignore
		$data = get_transient( 'iqapp_sso_' . $code );
		delete_transient( 'iqapp_sso_' . $code );
		nocache_headers();
		do_action( 'litespeed_control_set_nocache', 'IQ Training app sign-in' );
		if ( ! is_array( $data ) || empty( $data['user'] ) ) {
			wp_safe_redirect( home_url( '/login/' ) );
			exit;
		}
		$user_id = (int) $data['user'];
		if ( get_current_user_id() !== $user_id ) {
			wp_clear_auth_cookie();
			wp_set_current_user( $user_id );
			wp_set_auth_cookie( $user_id, true );
		}
		wp_safe_redirect( home_url( iqapp_clean_path( $data['path'] ) ) );
		exit;
	},
	1
);

/** /?iq_app_cert=COURSE_ID: LearnDash certificate link made in the web view's own session. */
add_action(
	'template_redirect',
	function () {
		if ( empty( $_GET['iq_app_cert'] ) || ! is_user_logged_in() || ! function_exists( 'learndash_get_course_certificate_link' ) ) { // phpcs:ignore
			return;
		}
		$course = absint( $_GET['iq_app_cert'] ); // phpcs:ignore
		$link   = learndash_get_course_certificate_link( $course, get_current_user_id() );
		nocache_headers();
		wp_safe_redirect( $link ? $link : home_url( '/user-dashboard/my-certificates/' ) );
		exit;
	},
	1
);

/* -------------------------------------------------------------------------
 * Routes
 * ---------------------------------------------------------------------- */

add_action( 'rest_api_init', 'iqapp_routes' );

function iqapp_routes() {
	$auth = 'iqapp_must_login';

	register_rest_route(
		IQAPP_NS,
		'/login',
		array(
			'methods'             => 'POST',
			'permission_callback' => '__return_true',
			'callback'            => 'iqapp_route_login',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/logout',
		array(
			'methods'             => 'POST',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_logout',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/me',
		array(
			'methods'             => 'GET',
			'permission_callback' => $auth,
			'callback'            => function () {
				return array( 'user' => iqapp_user_payload( wp_get_current_user() ) );
			},
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/prefs',
		array(
			'methods'             => 'POST',
			'permission_callback' => $auth,
			'callback'            => function ( WP_REST_Request $r ) {
				if ( null !== $r->get_param( 'read_aloud' ) ) {
					update_user_meta( get_current_user_id(), 'iq_tts_enabled', rest_sanitize_boolean( $r->get_param( 'read_aloud' ) ) ? '1' : '0' );
				}
				return array( 'user' => iqapp_user_payload( wp_get_current_user() ) );
			},
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/courses',
		array(
			'methods'             => 'GET',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_courses',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/courses/(?P<id>\d+)',
		array(
			'methods'             => 'GET',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_course',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/steps/(?P<id>\d+)',
		array(
			'methods'             => 'GET',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_step',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/steps/(?P<id>\d+)/complete',
		array(
			'methods'             => 'POST',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_complete',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/certificates',
		array(
			'methods'             => 'GET',
			'permission_callback' => $auth,
			'callback'            => 'iqapp_route_certificates',
		)
	);
	register_rest_route(
		IQAPP_NS,
		'/web-session',
		array(
			'methods'             => 'POST',
			'permission_callback' => $auth,
			'callback'            => function ( WP_REST_Request $r ) {
				$code = wp_generate_password( 32, false, false );
				set_transient(
					'iqapp_sso_' . $code,
					array(
						'user' => get_current_user_id(),
						'path' => iqapp_clean_path( (string) $r->get_param( 'path' ) ),
					),
					2 * MINUTE_IN_SECONDS
				);
				return array( 'url' => add_query_arg( 'iq_app_sso', $code, home_url( '/' ) ) );
			},
		)
	);
}

/* -------------------------------------------------------------------------
 * Help & support: the app talks to the same help system as the dashboard
 * (iq-help/v1 in the IQ Dashboard plugin), run here as the signed-in
 * learner, so tickets, staff replies, emails and badges all stay the same.
 * ---------------------------------------------------------------------- */

function iqapp_help_call( $method, $route, $params = array() ) {
	if ( ! post_type_exists( 'iq_help_request' ) ) {
		return iqapp_err( 'iqapp_no_help', 'Help isn\'t available right now.', 503 );
	}
	$req = new WP_REST_Request( $method, '/iq-help/v1' . $route );
	if ( 'GET' === $method ) {
		$req->set_query_params( $params );
	} else {
		$req->set_header( 'content-type', 'application/json' );
		$req->set_body( wp_json_encode( $params ) );
		$req->set_body_params( $params );
	}
	$res = rest_do_request( $req );
	if ( $res->is_error() ) {
		$err = $res->as_error();
		return iqapp_err( 'iqapp_help', $err->get_error_message() ? $err->get_error_message() : 'Something went wrong. Please try again.', $res->get_status() );
	}
	return $res->get_data();
}

/** The message text under every name the help module might read it by. */
function iqapp_help_text( $text ) {
	$text = trim( (string) $text );
	return array(
		'message' => $text,
		'text'    => $text,
		'body'    => $text,
		'content' => $text,
	);
}

add_action(
	'rest_api_init',
	function () {
		$auth = 'iqapp_must_login';
		register_rest_route(
			IQAPP_NS,
			'/help/requests',
			array(
				array(
					'methods'             => 'GET',
					'permission_callback' => $auth,
					'callback'            => function () {
						return iqapp_help_call( 'GET', '/requests', array( 'scope' => 'me' ) );
					},
				),
				array(
					'methods'             => 'POST',
					'permission_callback' => $auth,
					'callback'            => function ( WP_REST_Request $r ) {
						$text = trim( (string) $r->get_param( 'message' ) );
						if ( '' === $text ) {
							return iqapp_err( 'iqapp_empty', 'Please write a message so we know how to help.', 400 );
						}
						$topic   = sanitize_key( (string) $r->get_param( 'topic' ) );
						$subject = wp_html_excerpt( preg_replace( '/\s+/', ' ', $text ), 90, '…' );
						$params  = array_merge(
							iqapp_help_text( $text ),
							array(
								'topic'   => $topic,
								'subject' => $subject,
								'scope'   => 'me',
							)
						);
						$out = iqapp_help_call( 'POST', '/requests', $params );
						// Unknown topic on an older help module: send it as the closest known one.
						if ( is_wp_error( $out ) && in_array( $topic, array( 'teams', 'other' ), true ) ) {
							$params['topic'] = 'teams' === $topic ? 'access' : 'technical';
							$out             = iqapp_help_call( 'POST', '/requests', $params );
						}
						return $out;
					},
				),
			)
		);
		register_rest_route(
			IQAPP_NS,
			'/help/requests/(?P<id>\d+)',
			array(
				'methods'             => 'GET',
				'permission_callback' => $auth,
				'callback'            => function ( WP_REST_Request $r ) {
					$q = array();
					if ( $r->get_param( 'after' ) ) {
						$q['after'] = absint( $r->get_param( 'after' ) );
					}
					return iqapp_help_call( 'GET', '/requests/' . absint( $r['id'] ), $q );
				},
			)
		);
		register_rest_route(
			IQAPP_NS,
			'/help/requests/(?P<id>\d+)/messages',
			array(
				'methods'             => 'POST',
				'permission_callback' => $auth,
				'callback'            => function ( WP_REST_Request $r ) {
					$text = trim( (string) $r->get_param( 'message' ) );
					if ( '' === $text ) {
						return iqapp_err( 'iqapp_empty', 'Write a message first.', 400 );
					}
					return iqapp_help_call( 'POST', '/requests/' . absint( $r['id'] ) . '/messages', iqapp_help_text( $text ) );
				},
			)
		);
		register_rest_route(
			IQAPP_NS,
			'/help/requests/(?P<id>\d+)/status',
			array(
				'methods'             => 'POST',
				'permission_callback' => $auth,
				'callback'            => function ( WP_REST_Request $r ) {
					$status = 'resolved' === $r->get_param( 'status' ) ? 'resolved' : 'open';
					return iqapp_help_call( 'POST', '/requests/' . absint( $r['id'] ) . '/status', array( 'status' => $status ) );
				},
			)
		);
		register_rest_route(
			IQAPP_NS,
			'/help/unread',
			array(
				'methods'             => 'GET',
				'permission_callback' => $auth,
				'callback'            => function () {
					return iqapp_help_call( 'GET', '/unread' );
				},
			)
		);
	}
);

/* -------------------------------------------------------------------------
 * Account details: email and password, each confirmed with the current
 * password. A new password signs every other device out; this app gets a
 * fresh token back so it stays signed in.
 * ---------------------------------------------------------------------- */

add_action(
	'rest_api_init',
	function () {
		register_rest_route(
			IQAPP_NS,
			'/account/email',
			array(
				'methods'             => 'POST',
				'permission_callback' => 'iqapp_must_login',
				'callback'            => 'iqapp_route_email',
			)
		);
		register_rest_route(
			IQAPP_NS,
			'/account/password',
			array(
				'methods'             => 'POST',
				'permission_callback' => 'iqapp_must_login',
				'callback'            => 'iqapp_route_password',
			)
		);
	}
);

function iqapp_check_current_password( $user, $password ) {
	$key   = 'iqapp_pw_' . $user->ID;
	$tries = (int) get_transient( $key );
	if ( $tries >= 5 ) {
		return iqapp_err( 'iqapp_slow_down', 'Too many attempts. Please wait 15 minutes and try again.', 429 );
	}
	if ( '' === (string) $password || ! wp_check_password( (string) $password, $user->user_pass, $user->ID ) ) {
		set_transient( $key, $tries + 1, 15 * MINUTE_IN_SECONDS );
		return iqapp_err( 'iqapp_bad_password', 'Your current password isn\'t right.', 403 );
	}
	delete_transient( $key );
	return true;
}

function iqapp_route_email( WP_REST_Request $r ) {
	$user  = wp_get_current_user();
	$email = sanitize_email( (string) $r->get_param( 'email' ) );
	if ( ! is_email( $email ) ) {
		return iqapp_err( 'iqapp_bad_email', 'Enter a valid email address.', 400 );
	}
	if ( strtolower( $email ) === strtolower( $user->user_email ) ) {
		return array( 'user' => iqapp_user_payload( $user ) );
	}
	$ok = iqapp_check_current_password( $user, $r->get_param( 'password' ) );
	if ( is_wp_error( $ok ) ) {
		return $ok;
	}
	$other = email_exists( $email );
	if ( $other && (int) $other !== (int) $user->ID ) {
		return iqapp_err( 'iqapp_email_taken', 'Another account already uses that email.', 409 );
	}
	$res = wp_update_user(
		array(
			'ID'         => $user->ID,
			'user_email' => $email,
		)
	);
	if ( is_wp_error( $res ) ) {
		return iqapp_err( 'iqapp_email_failed', $res->get_error_message(), 400 );
	}
	// Keep the WooCommerce billing email in step, as the dashboard page does.
	if ( get_user_meta( $user->ID, 'billing_email', true ) ) {
		update_user_meta( $user->ID, 'billing_email', $email );
	}
	clean_user_cache( $user->ID );
	return array( 'user' => iqapp_user_payload( get_userdata( $user->ID ) ) );
}

function iqapp_route_password( WP_REST_Request $r ) {
	$user = wp_get_current_user();
	$new  = (string) $r->get_param( 'new_password' );
	$ok   = iqapp_check_current_password( $user, $r->get_param( 'current_password' ) );
	if ( is_wp_error( $ok ) ) {
		return $ok;
	}
	if ( strlen( $new ) < 8 ) {
		return iqapp_err( 'iqapp_weak', 'Use at least 8 characters for your new password.', 400 );
	}
	if ( wp_check_password( $new, $user->user_pass, $user->ID ) ) {
		return iqapp_err( 'iqapp_same', 'Your new password is the same as the current one.', 400 );
	}
	$res = wp_update_user(
		array(
			'ID'        => $user->ID,
			'user_pass' => $new,
		)
	);
	if ( is_wp_error( $res ) ) {
		return iqapp_err( 'iqapp_pw_failed', $res->get_error_message(), 400 );
	}
	// profile_update cleared every app token; give this device a new one.
	delete_user_meta( $user->ID, '_iq_app_tokens' );
	return array(
		'ok'    => true,
		'token' => iqapp_issue_token( $user->ID, 'Android app' ),
	);
}

function iqapp_route_login( WP_REST_Request $r ) {
	$login    = trim( (string) $r->get_param( 'username' ) );
	$password = (string) $r->get_param( 'password' );
	if ( '' === $login || '' === $password ) {
		return iqapp_err( 'iqapp_missing', 'Enter your email and password.', 400 );
	}
	$ip    = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : ''; // phpcs:ignore
	$key   = 'iqapp_try_' . md5( $ip . '|' . strtolower( $login ) );
	$tries = (int) get_transient( $key );
	if ( $tries >= 6 ) {
		return iqapp_err( 'iqapp_slow_down', 'Too many attempts. Please wait 15 minutes and try again.', 429 );
	}
	if ( is_email( $login ) ) {
		$by_email = get_user_by( 'email', $login );
		if ( $by_email ) {
			$login = $by_email->user_login;
		}
	}
	$user = wp_authenticate( $login, $password );
	if ( is_wp_error( $user ) ) {
		set_transient( $key, $tries + 1, 15 * MINUTE_IN_SECONDS );
		return iqapp_err( 'iqapp_bad_login', 'That email and password don\'t match. Check them and try again.', 401 );
	}
	delete_transient( $key );
	return array(
		'token' => iqapp_issue_token( $user->ID, (string) $r->get_param( 'device' ) ),
		'user'  => iqapp_user_payload( $user ),
	);
}

function iqapp_route_logout() {
	$found = iqapp_check_token( iqapp_request_token() );
	if ( $found ) {
		$tokens = get_user_meta( $found[0], '_iq_app_tokens', true );
		if ( is_array( $tokens ) ) {
			unset( $tokens[ $found[1] ] );
			update_user_meta( $found[0], '_iq_app_tokens', $tokens );
		}
	}
	return array( 'ok' => true );
}

function iqapp_route_courses() {
	if ( ! iqapp_ld_ready() ) {
		return iqapp_err( 'iqapp_no_ld', 'Courses are unavailable right now.', 503 );
	}
	$user_id = get_current_user_id();
	$courses = array();
	foreach ( (array) learndash_user_get_enrolled_courses( $user_id ) as $course_id ) {
		if ( 'publish' === get_post_status( $course_id ) ) {
			$courses[] = iqapp_course_summary( $user_id, (int) $course_id );
		}
	}
	$rank = array(
		'in_progress' => 0,
		'not_started' => 1,
		'completed'   => 2,
	);
	usort(
		$courses,
		function ( $a, $b ) use ( $rank ) {
			if ( $rank[ $a['status'] ] !== $rank[ $b['status'] ] ) {
				return $rank[ $a['status'] ] - $rank[ $b['status'] ];
			}
			if ( 'completed' === $a['status'] ) {
				return (int) $b['completed_at'] - (int) $a['completed_at'];
			}
			return (int) $b['last_active'] - (int) $a['last_active'];
		}
	);
	$resume = null;
	foreach ( $courses as $c ) {
		if ( 'in_progress' === $c['status'] && $c['resume_step_id'] ) {
			$resume = $c['id'];
			break;
		}
	}
	return array(
		'courses'          => $courses,
		'resume_course_id' => $resume,
		'counts'           => array(
			'in_progress' => count( wp_list_filter( $courses, array( 'status' => 'in_progress' ) ) ),
			'not_started' => count( wp_list_filter( $courses, array( 'status' => 'not_started' ) ) ),
			'completed'   => count( wp_list_filter( $courses, array( 'status' => 'completed' ) ) ),
		),
	);
}

function iqapp_route_course( WP_REST_Request $r ) {
	$user_id   = get_current_user_id();
	$course_id = (int) $r['id'];
	if ( ! iqapp_ld_ready() || ! iqapp_can_open_course( $user_id, $course_id ) ) {
		return iqapp_err( 'iqapp_no_access', 'You don\'t have access to this course.', 403 );
	}
	$outline = iqapp_outline( $user_id, $course_id );
	return array(
		'course'  => iqapp_course_summary( $user_id, $course_id ),
		'linear'  => $outline['linear'],
		'lessons' => $outline['lessons'],
		'quizzes' => $outline['quizzes'],
	);
}

/** Shared checks for a step: returns array( outline, found ) or WP_Error. */
function iqapp_step_context( $user_id, $course_id, $step_id ) {
	if ( ! iqapp_ld_ready() || ! iqapp_can_open_course( $user_id, $course_id ) ) {
		return iqapp_err( 'iqapp_no_access', 'You don\'t have access to this course.', 403 );
	}
	$outline = iqapp_outline( $user_id, $course_id );
	$found   = iqapp_find_step( $outline, $step_id );
	if ( ! $found ) {
		return iqapp_err( 'iqapp_not_in_course', 'This step isn\'t part of the course.', 404 );
	}
	if ( $found['node']['locked'] ) {
		return iqapp_err( 'iqapp_locked', 'Finish the earlier steps first.', 403 );
	}
	return array( $outline, $found );
}

function iqapp_step_web_path( $step_id, $course_id ) {
	$url = function_exists( 'learndash_get_step_permalink' ) ? learndash_get_step_permalink( $step_id, $course_id ) : get_permalink( $step_id );
	$path = iqapp_site_path( (string) $url );
	return '' !== $path ? $path : '/user-dashboard/my-courses/';
}

function iqapp_route_step( WP_REST_Request $r ) {
	$user_id   = get_current_user_id();
	$step_id   = (int) $r['id'];
	$course_id = (int) $r->get_param( 'course' );
	$ctx       = iqapp_step_context( $user_id, $course_id, $step_id );
	if ( is_wp_error( $ctx ) ) {
		return $ctx;
	}
	list( $outline, $found ) = $ctx;
	$node                    = $found['node'];
	$type                    = $node['type'];

	$html  = 'quiz' === $type ? '' : iqapp_step_html( $step_id );
	$video = null;
	if ( 'quiz' !== $type && function_exists( 'learndash_get_setting' ) ) {
		if ( learndash_get_setting( $step_id, 'lesson_video_enabled' ) ) {
			$video = (string) learndash_get_setting( $step_id, 'lesson_video_url' );
			$video = '' !== trim( $video ) ? trim( $video ) : null;
		}
	}

	// A lesson only completes once its topics and quizzes are done.
	$blocked  = null;
	$children = array();
	if ( 'lesson' === $type ) {
		foreach ( $outline['lessons'] as $lesson ) {
			if ( (int) $lesson['id'] === $step_id ) {
				$children = $lesson['children'];
			}
		}
		if ( ! $node['complete'] ) {
			foreach ( $children as $child ) {
				if ( ! $child['complete'] ) {
					$blocked = 'Finish the topics in this lesson first.';
					break;
				}
			}
		}
	}

	return array(
		'step'          => array(
			'id'              => $step_id,
			'type'            => $type,
			'title'           => $node['title'],
			'complete'        => $node['complete'],
			'html'            => $html,
			'video'           => $video,
			'audio'           => 'quiz' === $type ? null : iqapp_audio_url( $step_id ),
			'minutes'         => iqapp_minutes( $html ),
			'can_complete'    => 'quiz' !== $type && ! $node['complete'] && null === $blocked,
			'blocked_reason'  => $blocked,
			'web_path'        => iqapp_step_web_path( $step_id, $course_id ),
			'position'        => $found['pos'],
			'steps_total'     => count( $outline['flat'] ),
			'children'        => $children,
		),
		'course_id'     => $course_id,
		'course_title'  => iqapp_title( $course_id ),
		'prev'          => $found['prev'],
		'next'          => $found['next'],
		'read_aloud'    => '1' === (string) get_user_meta( $user_id, 'iq_tts_enabled', true ),
	);
}

function iqapp_route_complete( WP_REST_Request $r ) {
	$user_id   = get_current_user_id();
	$step_id   = (int) $r['id'];
	$course_id = (int) $r->get_param( 'course' );
	$ctx       = iqapp_step_context( $user_id, $course_id, $step_id );
	if ( is_wp_error( $ctx ) ) {
		return $ctx;
	}
	list( , $found ) = $ctx;
	if ( 'quiz' === $found['node']['type'] ) {
		return iqapp_err( 'iqapp_quiz', 'Quizzes complete when you pass them.', 400 );
	}
	if ( ! $found['node']['complete'] ) {
		// LearnDash's own completion: progress, activity, emails, course
		// completion and certificates all run exactly as on the website.
		learndash_process_mark_complete( $user_id, $step_id, false, $course_id );
	}
	$done = iqapp_is_complete( $user_id, $step_id, $course_id );
	if ( ! $done ) {
		return iqapp_err( 'iqapp_not_done', 'This step can\'t be marked complete yet. Finish its topics or quiz first.', 409 );
	}
	// Fresh outline after the change.
	$outline = iqapp_outline( $user_id, $course_id, true );
	$after   = iqapp_find_step( $outline, $step_id );
	return array(
		'complete'         => true,
		'course'           => iqapp_course_summary( $user_id, $course_id ),
		'course_completed' => function_exists( 'learndash_course_completed' ) ? (bool) learndash_course_completed( $user_id, $course_id ) : false,
		'next'             => $after ? $after['next'] : null,
	);
}

function iqapp_route_certificates() {
	global $wpdb;
	$user_id = get_current_user_id();
	$out     = array();
	$table   = $wpdb->prefix . 'iq_certificates';
	$have    = $wpdb->get_var( $wpdb->prepare( 'SHOW TABLES LIKE %s', $table ) ) === $table; // phpcs:ignore
	$seen    = array();

	if ( $have ) {
		$rows = $wpdb->get_results( // phpcs:ignore
			$wpdb->prepare( "SELECT * FROM {$table} WHERE user_id = %d ORDER BY completed_at DESC", $user_id ) // phpcs:ignore
		);
		foreach ( (array) $rows as $row ) {
			$course = (int) $row->course_id;
			if ( isset( $seen[ $course ] ) ) {
				continue; // newest record per course only
			}
			$seen[ $course ] = true;
			$expires         = ! empty( $row->expires_at ) ? strtotime( $row->expires_at . ' UTC' ) : null;
			$status          = (string) $row->status;
			if ( 'revoked' !== $status && $expires && $expires < time() ) {
				$status = 'expired';
			}
			$out[] = array(
				'course_id'    => $course,
				'course_title' => $row->course_title ? $row->course_title : iqapp_title( $course ),
				'name'         => $row->name,
				'code'         => $row->code,
				'completed_at' => ! empty( $row->completed_at ) ? strtotime( $row->completed_at . ' UTC' ) : null,
				'expires_at'   => $expires,
				'status'       => in_array( $status, array( 'valid', 'expired', 'revoked' ), true ) ? $status : 'valid',
				'verify_url'   => home_url( '/verify/' . rawurlencode( $row->code ) ),
				'pdf_path'     => '/?iq_app_cert=' . $course,
			);
		}
	}

	// Completed courses with a certificate that are not in the register yet.
	if ( iqapp_ld_ready() && function_exists( 'learndash_get_course_certificate_link' ) ) {
		foreach ( (array) learndash_user_get_enrolled_courses( $user_id ) as $course ) {
			$course = (int) $course;
			if ( isset( $seen[ $course ] ) || ! learndash_course_completed( $user_id, $course ) ) {
				continue;
			}
			if ( ! learndash_get_course_certificate_link( $course, $user_id ) ) {
				continue;
			}
			$out[] = array(
				'course_id'    => $course,
				'course_title' => iqapp_title( $course ),
				'name'         => null,
				'code'         => null,
				'completed_at' => (int) learndash_user_get_course_completed_date( $user_id, $course ),
				'expires_at'   => null,
				'status'       => 'valid',
				'verify_url'   => null,
				'pdf_path'     => '/?iq_app_cert=' . $course,
			);
		}
	}

	return array(
		'certificates' => $out,
		'print_path'   => '/user-dashboard/my-certificates/',
	);
}
