const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');

initializeApp();
const db = getFirestore();
const auth = getAuth();
const REGION = 'us-central1';
const LOGIN_DOMAIN = 'users.kingrestaurant.app';
const STAFF_ROLES = new Set(['supervisor', 'inventory', 'kitchen', 'cashier']);

async function requireSupervisor(request) {
  if (!request.auth) throw new HttpsError('unauthenticated', 'سجّل الدخول أولاً.');
  const snap = await db.collection('users').doc(request.auth.uid).get();
  if (!snap.exists) throw new HttpsError('permission-denied', 'ملف المشرف غير موجود.');
  const profile = snap.data();
  if (profile.role !== 'supervisor' || !profile.restaurantId) {
    throw new HttpsError('permission-denied', 'إدارة المستخدمين متاحة للمشرف فقط.');
  }
  return { uid: request.auth.uid, restaurantId: profile.restaurantId };
}

function normalizeUsername(value) {
  const username = String(value || '').trim().toLowerCase();
  if (!/^[a-z0-9._-]{3,24}$/.test(username)) {
    throw new HttpsError('invalid-argument', 'اسم المستخدم يجب أن يكون 3–24 حرفاً إنجليزياً أو رقماً.');
  }
  return username;
}

function validatePassword(value) {
  if (typeof value !== 'string' || value.length < 8 || value.length > 128) {
    throw new HttpsError('invalid-argument', 'كلمة المرور يجب أن تكون من 8 إلى 128 حرفاً.');
  }
}

exports.createStaffUser = onCall({ region: REGION }, async (request) => {
  const supervisor = await requireSupervisor(request);
  const username = normalizeUsername(request.data.username);
  const name = String(request.data.name || '').trim();
  const phone = String(request.data.phone || '').trim();
  const role = String(request.data.role || '');
  const password = request.data.password;
  if (!name || name.length > 100) throw new HttpsError('invalid-argument', 'اسم الموظف مطلوب.');
  if (!STAFF_ROLES.has(role)) throw new HttpsError('invalid-argument', 'القسم المحدد غير صالح.');
  validatePassword(password);

  const email = username + '@' + LOGIN_DOMAIN;
  let created;
  try {
    created = await auth.createUser({ email, password, displayName: name, disabled: false });
    await db.collection('users').doc(created.uid).create({
      uid: created.uid, username, name, phone, role,
      restaurantId: supervisor.restaurantId,
      createdBy: supervisor.uid, createdAt: new Date(), active: true
    });
  } catch (error) {
    if (created) await auth.deleteUser(created.uid).catch(() => {});
    if (error.code === 'auth/email-already-exists' || error.code === 6) {
      throw new HttpsError('already-exists', 'اسم المستخدم مستخدم مسبقاً. اختر اسماً آخر.');
    }
    console.error('createStaffUser failed', error);
    throw new HttpsError('internal', 'تعذر إنشاء الحساب. تحقق من البيانات ثم حاول مجدداً.');
  }
  return { uid: created.uid, username, role };
});

exports.setStaffPassword = onCall({ region: REGION }, async (request) => {
  const supervisor = await requireSupervisor(request);
  const uid = String(request.data.uid || '');
  const password = request.data.password;
  if (!uid) throw new HttpsError('invalid-argument', 'معرّف المستخدم مطلوب.');
  validatePassword(password);
  const target = await db.collection('users').doc(uid).get();
  if (!target.exists || target.data().restaurantId !== supervisor.restaurantId) {
    throw new HttpsError('not-found', 'المستخدم غير موجود ضمن هذا المطعم.');
  }
  try {
    await auth.updateUser(uid, { password });
  } catch (error) {
    console.error('setStaffPassword failed', error);
    throw new HttpsError('internal', 'تعذر تحديث كلمة المرور.');
  }
  return { uid, updated: true };
});
