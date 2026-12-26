const functions = require('firebase-functions');
const admin = require('firebase-admin');

// -----------------------------------------------------------------------------
// The bundled serviceAccountKey.json is gone.
//
// A Cloud Function already runs with full admin rights, so initializeApp() needs
// no credentials. The old code shipped a real service-account private key inside
// the deployed source, which is both unnecessary and a key sitting somewhere it
// does not need to be. That key should now be rotated in the Firebase console.
// -----------------------------------------------------------------------------
admin.initializeApp();

const delivery = require('./products/delivery');
const sweeper = require('./products/sweeper');
const orderStamp = require('./products/orderStamp');
const assignDriver = require('./products/assignDriver');

// Multivendor delivery function
exports.deliveryDispatch = delivery.dispatch;

// Har minute chalta hai: jis order par driver ne samay par jawab nahi diya,
// use agle driver ke liye khol deta hai. Poori wajah sweeper.js me likhi hai.
exports.driverRequestSweeper = sweeper.driverRequestSweeper;

// Naye order par isPosOrder ki mohar - bina iske wo panel ki list mein
// dikhte hi nahi the. Poori wajah products/orderStamp.js mein likhi hai.
exports.stampNewOrder = orderStamp.stampNewOrder;

// Panel se order kisi chune hue delivery man ko dena, aur galat aadmi ne le
// liya ho to badalna. Sirf panel ka server bula sakta hai (x-admin-secret).
// Naya APK ki zaroorat nahi - poori wajah products/assignDriver.js mein.
exports.assignOrderToDriver = assignDriver.assignOrderToDriver;

// -----------------------------------------------------------------------------
// Delete a Firebase Auth account.
//
// WHAT WAS WRONG
// The whole function used to be:
//
//     exports.deleteUser = functions.https.onCall(async (data, context) => {
//         await admin.auth().deleteUser(data.uid)...
//     });
//
// `context` was accepted and then never looked at, so there was no check of any
// kind. An HTTPS function is reachable by anyone, which meant ANY person on the
// internet could post a uid and delete that account - the admin's, a driver's,
// a restaurant's. It also answered "Successfully deleted user" even when the
// delete had failed.
//
// WHO IS ALLOWED NOW
//   1. A signed-in user deleting their OWN account. The three apps already send
//      an Authorization: Bearer <idToken> header and only ever pass their own
//      uid, so nothing changes for them.
//   2. The admin panel's SERVER, which sends a shared secret header. The panel's
//      browser pages used to call this URL directly with no credentials at all;
//      they now go through the panel's own /admin/delete-auth-user route, which
//      checks the panel login first. The secret never reaches the browser.
//
// The secret lives in cloud-functions/deliveryDispatch/.env (gitignored) as
// ADMIN_DELETE_SECRET, and must match ADMIN_DELETE_SECRET in the panel's .env.
// -----------------------------------------------------------------------------
function isTrustedServerCall(context) {
  // The secret comes from functions/.env, which the Firebase CLI uploads as an
  // environment variable at deploy time. (functions.config() was the first
  // choice, but that API is deprecated and shuts down in March 2027.)
  const expected = process.env.ADMIN_DELETE_SECRET;

  // No secret configured means server-to-server calls are simply not allowed.
  if (!expected) return false;

  const req = context.rawRequest;
  if (!req || !req.headers) return false;

  const provided = req.headers['x-admin-secret'];
  if (!provided) return false;

  // Constant-length compare, so the answer does not leak the secret one char at a time.
  const a = Buffer.from(String(provided));
  const b = Buffer.from(String(expected));
  if (a.length !== b.length) return false;
  return require('crypto').timingSafeEqual(a, b);
}

exports.deleteUser = functions.https.onCall(async (data, context) => {
  const uid = data && data.uid ? String(data.uid) : '';

  if (!uid) {
    throw new functions.https.HttpsError('invalid-argument', 'uid is required.');
  }

  const isSelf = !!(context.auth && context.auth.uid === uid);
  const isServer = isTrustedServerCall(context);

  if (!isSelf && !isServer) {
    console.log('deleteUser refused for uid ' + uid + ' - caller is neither the owner nor the panel.');
    throw new functions.https.HttpsError(
      'permission-denied',
      'You may only delete your own account.'
    );
  }

  try {
    await admin.auth().deleteUser(uid);
    console.log('Deleted auth user ' + uid + (isSelf ? ' (self)' : ' (panel)'));
    // Both shapes are returned because the apps read result.success and the
    // panel reads result.
    return { success: true, result: 'Successfully deleted user' };
  } catch (error) {
    // An account that is already gone counts as done. The panel deletes people
    // who may never have had an auth account (phone-only records, or a row
    // deleted earlier), and that must not show up as an error.
    if (error && error.code === 'auth/user-not-found') {
      console.log('Auth user ' + uid + ' did not exist, treating as deleted.');
      return { success: true, result: 'User already deleted' };
    }
    console.log('Error deleting user ' + uid + ':', error);
    // A failure must not come back looking like a success, which is what the
    // old code did.
    throw new functions.https.HttpsError('internal', error.message || 'Could not delete user.');
  }
});
