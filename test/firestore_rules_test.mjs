// Run with:
// firebase emulators:exec --only auth,firestore --config firebase.test.json --project demo-skillswap "node test/firestore_rules_test.mjs"

const projectId = process.env.GCLOUD_PROJECT ?? 'demo-skillswap';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;

if (!authHost || !firestoreHost) {
  throw new Error('Run this file through Firebase Auth and Firestore emulators.');
}

async function createTestUser(email) {
  const url = new URL(
    `http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp`,
  );
  url.searchParams.set('key', 'fake-api-key');
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'test-password-123', returnSecureToken: true }),
  });
  if (!response.ok) {
    throw new Error(`Auth emulator could not create a test user (${response.status}).`);
  }
  return response.json();
}

function profileFields(uid, email, { name = 'Ayu Lestari', extra = {} } = {}) {
  return {
    id: { stringValue: uid },
    email: { stringValue: email },
    name: { stringValue: name },
    university: { stringValue: 'Universitas Indonesia' },
    major: { stringValue: 'Informatika' },
    year: { integerValue: '2024' },
    teachSkillIds: { arrayValue: { values: [] } },
    learnSkillIds: { arrayValue: { values: [] } },
    availability: { arrayValue: { values: [] } },
    learningMode: { stringValue: 'online' },
    rating: { integerValue: '0' },
    ratingCount: { integerValue: '0' },
    ratingSum: { integerValue: '0' },
    totalSessions: { integerValue: '0' },
    ...extra,
  };
}

async function firestoreRequest(path, { token, method = 'GET', body } = {}) {
  const response = await fetch(`http://${firestoreHost}/v1/${path}`, {
    method,
    headers: {
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  return { status: response.status, body: await response.json().catch(() => null) };
}

async function commitWrites(token, writes) {
  return firestoreRequest(
    `projects/${projectId}/databases/(default)/documents:commit`,
    { token, method: 'POST', body: { writes } },
  );
}

function restDocument(path, fields, { serverTimestamps = [], mask } = {}) {
  return {
    update: {
      name: `projects/${projectId}/databases/(default)/documents/${path}`,
      fields,
    },
    ...(mask ? { updateMask: { fieldPaths: mask } } : {}),
    ...(serverTimestamps.length
      ? {
          updateTransforms: serverTimestamps.map((fieldPath) => ({
            fieldPath,
            setToServerValue: 'REQUEST_TIME',
          })),
        }
      : {}),
  };
}

const stringValue = (value) => ({ stringValue: value });
const integerValue = (value) => ({ integerValue: String(value) });
const stringArray = (values) => ({
  arrayValue: { values: values.map(stringValue) },
});

function documentPath(uid) {
  return `projects/${projectId}/databases/(default)/documents/users/${encodeURIComponent(uid)}`;
}

function publicDocumentPath(uid) {
  return `projects/${projectId}/databases/(default)/documents/public_profiles/${encodeURIComponent(uid)}`;
}

function publicProfileFields(uid, { extra = {} } = {}) {
  return {
    id: { stringValue: uid },
    name: { stringValue: 'Ayu Lestari' },
    university: { stringValue: 'Universitas Indonesia' },
    major: { stringValue: 'Informatika' },
    year: { integerValue: '2024' },
    teachSkillIds: { arrayValue: { values: [{ stringValue: 'python' }] } },
    learnSkillIds: { arrayValue: { values: [{ stringValue: 'ui-ux' }] } },
    availability: { arrayValue: { values: [] } },
    learningMode: { stringValue: 'online' },
    rating: { integerValue: '0' },
    ratingCount: { integerValue: '0' },
    ratingSum: { integerValue: '0' },
    ...extra,
  };
}

async function expectStatus(label, result, expected) {
  if (result.status !== expected) {
    throw new Error(
      `${label}: expected HTTP ${expected}, got ${result.status}: ${JSON.stringify(result.body)}`,
    );
  }
}

const owner = await createTestUser('profile-owner@example.test');
const stranger = await createTestUser('profile-stranger@example.test');
const bystander = await createTestUser('profile-bystander@example.test');
const ownerPath = documentPath(owner.localId);

await expectStatus(
  'owner creates a valid profile',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/users?documentId=${encodeURIComponent(owner.localId)}`,
    {
      token: owner.idToken,
      method: 'POST',
      body: { fields: profileFields(owner.localId, owner.email) },
    },
  ),
  200,
);

await expectStatus(
  'owner reads their profile',
  await firestoreRequest(ownerPath, { token: owner.idToken }),
  200,
);

await expectStatus(
  'another account cannot read the profile',
  await firestoreRequest(ownerPath, { token: stranger.idToken }),
  403,
);

await expectStatus(
  'another account cannot update the profile',
  await firestoreRequest(`${ownerPath}?updateMask.fieldPaths=name`, {
    token: stranger.idToken,
    method: 'PATCH',
    body: { fields: { name: { stringValue: 'Changed by stranger' } } },
  }),
  403,
);

await expectStatus(
  'owner can update an allowed profile field',
  await firestoreRequest(`${ownerPath}?updateMask.fieldPaths=name`, {
    token: owner.idToken,
    method: 'PATCH',
    body: { fields: { name: { stringValue: 'Ayu Updated' } } },
  }),
  200,
);

await expectStatus(
  'owner cannot change rating fields',
  await firestoreRequest(`${ownerPath}?updateMask.fieldPaths=rating`, {
    token: owner.idToken,
    method: 'PATCH',
    body: { fields: { rating: { integerValue: '100' } } },
  }),
  403,
);

await expectStatus(
  'owner cannot create a profile under another uid',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/users?documentId=${encodeURIComponent(stranger.localId)}`,
    {
      token: owner.idToken,
      method: 'POST',
      body: { fields: profileFields(stranger.localId, owner.email) },
    },
  ),
  403,
);

await expectStatus(
  'profile create rejects unexpected fields',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/users?documentId=${encodeURIComponent(stranger.localId)}`,
    {
      token: stranger.idToken,
      method: 'POST',
      body: {
        fields: profileFields(stranger.localId, stranger.email, {
          extra: { role: { stringValue: 'admin' } },
        }),
      },
    },
  ),
  403,
);

const publicPath = publicDocumentPath(owner.localId);
await expectStatus(
  'owner creates a public profile without private account fields',
  await firestoreRequest(
    `${publicPath.split('/documents/')[0]}/documents/public_profiles?documentId=${encodeURIComponent(owner.localId)}`,
    {
      token: owner.idToken,
      method: 'POST',
      body: { fields: publicProfileFields(owner.localId) },
    },
  ),
  200,
);

const publicRead = await firestoreRequest(publicPath, { token: stranger.idToken });
await expectStatus('signed-in user reads a public profile', publicRead, 200);
if ('email' in (publicRead.body?.fields ?? {})) {
  throw new Error('Public profile unexpectedly contains private account fields.');
}

await expectStatus(
  'signed-out user cannot read public profiles',
  await firestoreRequest(publicPath),
  403,
);

await expectStatus(
  'owner cannot add email to a public profile',
  await firestoreRequest(`${publicPath}?updateMask.fieldPaths=email`, {
    token: owner.idToken,
    method: 'PATCH',
    body: { fields: { email: { stringValue: owner.email } } },
  }),
  403,
);

await expectStatus(
  'owner cannot publish an unsupported skill',
  await firestoreRequest(`${publicPath}?updateMask.fieldPaths=teachSkillIds`, {
    token: owner.idToken,
    method: 'PATCH',
    body: {
      fields: {
        teachSkillIds: { arrayValue: { values: [{ stringValue: 'admin' }] } },
      },
    },
  }),
  403,
);

await expectStatus(
  'receiver creates a valid profile',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/users?documentId=${encodeURIComponent(stranger.localId)}`,
    {
      token: stranger.idToken,
      method: 'POST',
      body: {
        fields: profileFields(stranger.localId, stranger.email, {
          extra: {
            teachSkillIds: stringArray(['ui-ux']),
            learnSkillIds: stringArray(['python']),
          },
        }),
      },
    },
  ),
  200,
);

await expectStatus(
  'receiver creates a public profile',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/public_profiles?documentId=${encodeURIComponent(stranger.localId)}`,
    {
      token: stranger.idToken,
      method: 'POST',
      body: {
        fields: publicProfileFields(stranger.localId, {
          extra: {
            teachSkillIds: stringArray(['ui-ux']),
            learnSkillIds: stringArray(['python']),
          },
        }),
      },
    },
  ),
  200,
);

await expectStatus(
  'sender adds skills required for a request',
  await firestoreRequest(`${ownerPath}?updateMask.fieldPaths=teachSkillIds&updateMask.fieldPaths=learnSkillIds`, {
    token: owner.idToken,
    method: 'PATCH',
    body: {
      fields: {
        teachSkillIds: stringArray(['python']),
        learnSkillIds: stringArray(['digital-marketing']),
      },
    },
  }),
  200,
);

await expectStatus(
  'sender publishes requestable skills',
  await firestoreRequest(`${publicPath}?updateMask.fieldPaths=teachSkillIds&updateMask.fieldPaths=learnSkillIds`, {
    token: owner.idToken,
    method: 'PATCH',
    body: {
      fields: {
        teachSkillIds: stringArray(['python']),
        learnSkillIds: stringArray(['digital-marketing']),
      },
    },
  }),
  200,
);

const requestId = 'rules-test-request';
const activeKey = `${owner.localId}|${stranger.localId}|python|ui-ux`;
const requestPath = `projects/${projectId}/databases/(default)/documents/requests/${requestId}`;
await expectStatus(
  'sender creates a request and its active key atomically',
  await commitWrites(owner.idToken, [
    restDocument(`requests/${requestId}`, {
      sender_id: stringValue(owner.localId),
      receiver_id: stringValue(stranger.localId),
      teach_skill_id: stringValue('python'),
      learn_skill_id: stringValue('ui-ux'),
      active_key: stringValue(activeKey),
      message: stringValue('Could we swap Python and UI/UX?'),
      status: stringValue('pending'),
    }, { serverTimestamps: ['created_at'] }),
    restDocument(`active_request_keys/${activeKey}`, {
      request_id: stringValue(requestId),
      sender_id: stringValue(owner.localId),
      receiver_id: stringValue(stranger.localId),
      teach_skill_id: stringValue('python'),
      learn_skill_id: stringValue('ui-ux'),
    }),
  ]),
  200,
);

await expectStatus(
  'unrelated signed-in account cannot read a request',
  await firestoreRequest(requestPath, { token: bystander.idToken }),
  403,
);

await expectStatus(
  'sender cannot create the same active request twice',
  await commitWrites(owner.idToken, [
    restDocument(`requests/${requestId}-duplicate`, {
      sender_id: stringValue(owner.localId),
      receiver_id: stringValue(stranger.localId),
      teach_skill_id: stringValue('python'),
      learn_skill_id: stringValue('ui-ux'),
      active_key: stringValue(activeKey),
      message: stringValue('Duplicate request'),
      status: stringValue('pending'),
    }, { serverTimestamps: ['created_at'] }),
    restDocument(`active_request_keys/${activeKey}`, {
      request_id: stringValue(`${requestId}-duplicate`),
      sender_id: stringValue(owner.localId),
      receiver_id: stringValue(stranger.localId),
      teach_skill_id: stringValue('python'),
      learn_skill_id: stringValue('ui-ux'),
    }),
  ]),
  403,
);

await expectStatus(
  'chat is unavailable while the request is pending',
  await commitWrites(owner.idToken, [
    restDocument('messages/rules-test-message-pending', {
      conversation_id: stringValue(requestId),
      sender_id: stringValue(owner.localId),
      message: stringValue('Hello'),
      read_status: { booleanValue: false },
    }, { serverTimestamps: ['timestamp'] }),
  ]),
  403,
);

await expectStatus(
  'receiver accepts a pending request',
  await firestoreRequest(`${requestPath}?updateMask.fieldPaths=status`, {
    token: stranger.idToken,
    method: 'PATCH',
    body: { fields: { status: stringValue('accepted') } },
  }),
  200,
);

await expectStatus(
  'request participants can send a chat message after acceptance',
  await commitWrites(owner.idToken, [
    restDocument('messages/rules-test-message', {
      conversation_id: stringValue(requestId),
      sender_id: stringValue(owner.localId),
      message: stringValue('Hello'),
      read_status: { booleanValue: false },
    }, { serverTimestamps: ['timestamp'] }),
  ]),
  200,
);

await expectStatus(
  'unrelated signed-in account cannot read chat messages',
  await firestoreRequest(
    `projects/${projectId}/databases/(default)/documents/messages/rules-test-message`,
    { token: bystander.idToken },
  ),
  403,
);

const sessionId = `${requestId}__python`;
const startAt = new Date(Date.now() + 60_000);
const endAt = new Date(Date.now() + 120_000);
const sessionFields = {
  id: stringValue(sessionId),
  request_id: stringValue(requestId),
  skill_id: stringValue('python'),
  teacher_id: stringValue(owner.localId),
  learner_id: stringValue(stranger.localId),
  start_at: { timestampValue: startAt.toISOString() },
  end_at: { timestampValue: endAt.toISOString() },
  mode: stringValue('online'),
  meeting_link: stringValue('https://example.test/meeting'),
  status: stringValue('upcoming'),
  created_by: stringValue(owner.localId),
};
const sessionPath = `projects/${projectId}/databases/(default)/documents/sessions/${sessionId}`;

await expectStatus(
  'accepted request participant schedules a session',
  await commitWrites(owner.idToken, [
    restDocument(`sessions/${sessionId}`, sessionFields, {
      serverTimestamps: ['created_at'],
    }),
  ]),
  200,
);

await expectStatus(
  'unrelated signed-in account cannot read a session',
  await firestoreRequest(sessionPath, { token: bystander.idToken }),
  403,
);

await expectStatus(
  'participant starts an upcoming session',
  await firestoreRequest(`${sessionPath}?updateMask.fieldPaths=status`, {
    token: owner.idToken,
    method: 'PATCH',
    body: { fields: { status: stringValue('ongoing') } },
  }),
  200,
);

await expectStatus(
  'session cannot be completed before its end time',
  await firestoreRequest(`${sessionPath}?updateMask.fieldPaths=status`, {
    token: owner.idToken,
    method: 'PATCH',
    body: { fields: { status: stringValue('completed') } },
  }),
  403,
);

await expectStatus(
  'review is blocked until the session is completed',
  await commitWrites(owner.idToken, [
    restDocument(`reviews/${sessionId}__${owner.localId}`, {
      session_id: stringValue(sessionId),
      reviewer_id: stringValue(owner.localId),
      reviewed_user_id: stringValue(stranger.localId),
      rating: integerValue(5),
      comment: stringValue('Great session'),
    }, { serverTimestamps: ['created_at'] }),
  ]),
  403,
);

console.log('Firestore security tests passed: profiles, request authorization and duplicate prevention, accepted-only chat, session participation/status, and review restrictions.');
