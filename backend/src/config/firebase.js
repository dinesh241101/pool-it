// firebase-admin@14 requires Node >= 22 and pulls in ESM-only `jose`.
// Loading it at module import crashes every route on older runtimes with
// "require() of ES Module ... jose ... not supported". Load it lazily so the
// OTP auth flow never depends on Firebase being available.
let app = null;

function loadAdmin() {
  try {
    return {
      app: require('firebase-admin/app'),
      auth: require('firebase-admin/auth'),
    };
  } catch (err) {
    console.error('[firebase] firebase-admin failed to load:', err.message);
    const e = new Error('Google sign-in is not available on the server');
    e.status = 503;
    e.cause = err;
    throw e;
  }
}

function getFirebaseApp() {
  if (app) return app;

  const admin = loadAdmin();
  const { initializeApp, getApps, cert } = admin.app;

  const existing = getApps();
  if (existing.length > 0) {
    app = existing[0];
    return app;
  }

  const projectId = process.env.FIREBASE_PROJECT_ID;
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
  const privateKey = (process.env.FIREBASE_PRIVATE_KEY || '').replace(/\\n/g, '\n');

  if (projectId && clientEmail && privateKey) {
    app = initializeApp({
      credential: cert({ projectId, clientEmail, privateKey }),
      projectId,
    });
    return app;
  }

  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    app = initializeApp();
    return app;
  }

  const err = new Error('Google sign-in is not configured on the server');
  err.status = 503;
  throw err;
}

async function verifyFirebaseIdToken(idToken) {
  const admin = loadAdmin();
  const auth = admin.auth.getAuth(getFirebaseApp());
  return auth.verifyIdToken(idToken, true);
}

// Safe, secret-free snapshot for /api/health. It answers "is Google sign-in
// wired up on the server?" without ever returning credential values.
function getFirebaseStatus() {
  const result = {
    ready: false,
    reason: 'not_configured',
    detail: '',
  };

  try {
    loadAdmin();
  } catch (err) {
    result.reason = 'module_load_failed';
    const cause = err?.cause || err;
    if (cause?.code === 'ERR_MODULE_NOT_FOUND' || /cannot find module/i.test(cause?.message || '')) {
      result.detail = 'firebase-admin is not installed in the deployment';
    } else if (cause?.code === 'ERR_REQUIRE_ESM' || /es module/i.test(cause?.message || '')) {
      result.detail = 'Node runtime is too old; firebase-admin 14 requires Node 22.x';
    } else {
      result.detail = 'firebase-admin failed to load: ' + (cause?.message || err?.message || 'unknown error');
    }
    return result;
  }

  const hasCredentials = Boolean(
    process.env.FIREBASE_PROJECT_ID &&
      process.env.FIREBASE_CLIENT_EMAIL &&
      process.env.FIREBASE_PRIVATE_KEY
  );
  if (!hasCredentials && !process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    result.detail =
      'Set FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL and FIREBASE_PRIVATE_KEY in the server environment';
    return result;
  }

  result.ready = true;
  result.reason = 'ok';
  return result;
}

module.exports = { getFirebaseApp, verifyFirebaseIdToken, getFirebaseStatus };
