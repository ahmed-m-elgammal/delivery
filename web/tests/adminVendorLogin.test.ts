// The login a shop gets when an admin adds it: the address the form shows, the
// password the admin reads out, and the function's answers worded.
//
// The form has to show an address before anything exists, so the rule is
// checked here as well as in the function (create-vendor-login/rules.ts). These
// tests are the record of what the two sides agree on.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { VendorLoginError } from '../src/features/admin-vendors/domain/vendor-login.ts';
import {
  generatePassword,
  INTERNAL_DOMAIN,
  loginAddress,
  loginLocalPart,
  PASSWORD_LENGTH,
  parseVendorLogin,
  passwordProblem,
  vendorLoginFailureFrom,
} from '../src/features/admin-vendors/domain/vendor-login.ts';
import {
  createShopAndLogin,
  loginForRetry,
  previewShop,
} from '../src/features/admin-vendors/presentation/create-flow.ts';

test('the English name becomes the address: lowercase, spaces and punctuation to underscores', () => {
  assert.equal(loginLocalPart('Pizza Corner', 'pizza-corner'), 'pizza_corner');
  assert.equal(loginLocalPart('  El-Nour   Supermarket ', 'x'), 'el_nour_supermarket');
  assert.equal(loginLocalPart("Abu Tarek's Grill", 'x'), 'abu_tarek_s_grill');
  assert.equal(loginLocalPart('Café Noir', 'x'), 'cafe_noir');
  assert.equal(loginAddress('Pizza Corner', 'pizza-corner'), 'pizza_corner@marketak.internal');
});

test('a name that leaves nothing behind falls back to the slug, then to vendor', () => {
  // a name typed in Arabic is not an address on this domain
  assert.equal(loginLocalPart('بيتزا كورنر', 'pizza-corner'), 'pizza_corner');
  assert.equal(loginLocalPart('!!!', 'el-nour'), 'el_nour');
  assert.equal(loginLocalPart('', ''), 'vendor');
  assert.equal(loginLocalPart('a', 'b'), 'vendor');
});

test('the domain is the reserved one, and it is the only one this screen shows', () => {
  assert.equal(INTERNAL_DOMAIN, 'marketak.internal');
  assert.equal(loginAddress('Abu Tarek', 'abu').endsWith(`@${INTERNAL_DOMAIN}`), true);
});

test('a generated password is 16 characters of letters and digits, never a look-alike', () => {
  const password = generatePassword(() => new Uint8Array(PASSWORD_LENGTH * 4).fill(7));
  assert.equal(password.length, PASSWORD_LENGTH);
  assert.match(password, /^[A-Za-z0-9]+$/);
  // 0/O/1/l/I are left out: this one is read out loud or typed off a screen
  for (const character of ['0', 'O', '1', 'l', 'I']) {
    assert.equal(password.includes(character), false, character);
  }
  assert.equal(passwordProblem(password), false);
});

test('a generated password always carries a letter and a digit', () => {
  // the function refuses a password with no digit, so a generated one that had
  // none would be refused with a sentence about a shape nobody typed
  for (let run = 0; run < 200; run += 1) {
    const password = generatePassword();
    assert.match(password, /[A-Za-z]/);
    assert.match(password, /[0-9]/);
    assert.equal(passwordProblem(password), false);
  }
});

test('two passwords are not the same one', () => {
  const first = generatePassword();
  const second = generatePassword();
  assert.equal(first.length, PASSWORD_LENGTH);
  assert.notEqual(first, second);
});

test('a password is judged by the same shape the function checks', () => {
  assert.equal(passwordProblem('short'), true);
  assert.equal(passwordProblem('x'.repeat(73)), true);
  // letters alone or digits alone are refused: the function refuses them too
  assert.equal(passwordProblem('abcdefghijklmnop'), true);
  assert.equal(passwordProblem('1234567890123456'), true);
  // a space is the character that gets lost when a password is read out loud
  assert.equal(passwordProblem('Kx7m Qp2rTv9wZd'), true);
  assert.equal(passwordProblem('Kx7mQp2rTv9wZd4n'), false);
});

/** A repository that answers what a test needs and records the order of calls. */
function fakeRepo(options: {
  createFails?: boolean;
  loginFails?: { code: string; email?: string };
}) {
  const calls: string[] = [];
  return {
    calls,
    repo: {
      create: (vendor: { nameEn: string }) => {
        calls.push(`create:${vendor.nameEn}`);
        return options.createFails
          ? Promise.reject(new Error('boom'))
          : Promise.resolve('v-1');
      },
      createOwnerLogin: (vendorId: string) => {
        calls.push(`login:${vendorId}`);
        if (options.loginFails) {
          const error = new Error('login') as Error & { code: string; email: string | null };
          error.code = options.loginFails.code;
          error.email = options.loginFails.email ?? null;
          Object.setPrototypeOf(error, VendorLoginError.prototype);
          return Promise.reject(error);
        }
        return Promise.resolve({ email: 'pizza_corner@marketak.internal', created: true });
      },
    },
  };
}

const VENDOR = {
  typeCode: 'restaurant' as const,
  slug: 'pizza-corner',
  nameAr: 'بيتزا كورنر',
  nameEn: 'Pizza Corner',
  deliveryMode: 'platform_riders' as const,
};

test('the shop is reported to the list before the login is attempted', async () => {
  const { repo, calls } = fakeRepo({ loginFails: { code: 'failed' } });
  const made: string[] = [];
  const outcome = await createShopAndLogin(repo, VENDOR, { password: 'Kx7mQp2rTv9wZd4n' }, (id) =>
    made.push(id));
  // the shop was made, and the screen heard about it, even though the login did not go
  assert.deepEqual(calls, ['create:Pizza Corner', 'login:v-1']);
  assert.deepEqual(made, ['v-1']);
  assert.equal(outcome.stage, 'login');
});

test('a shop that was not made is not reported, and no login is attempted', async () => {
  const { repo, calls } = fakeRepo({ createFails: true });
  const made: string[] = [];
  const outcome = await createShopAndLogin(repo, VENDOR, { password: 'x' }, (id) => made.push(id));
  assert.deepEqual(calls, ['create:Pizza Corner']);
  assert.deepEqual(made, []);
  assert.equal(outcome.stage, 'vendor');
});

test('the retry links the login the server kept, instead of making a third one', () => {
  const kept = {
    stage: 'login' as const,
    vendorId: 'v-1',
    failure: 'loginKept' as const,
    keptEmail: 'pizza_corner_2@marketak.internal',
  };
  assert.deepEqual(loginForRetry(kept, { password: 'Kx7mQp2rTv9wZd4n' }), {
    password: '',
    existingEmail: 'pizza_corner_2@marketak.internal',
  });
  // every other failure is the same request again
  const other = { stage: 'login' as const, vendorId: 'v-1', failure: 'failed' as const, keptEmail: null };
  assert.deepEqual(loginForRetry(other, { password: 'Kx7mQp2rTv9wZd4n' }), {
    password: 'Kx7mQp2rTv9wZd4n',
  });
});

test('the preview follows the shop that exists, not the field', () => {
  const draft = { nameEn: 'Pizza Corner', slug: 'pizza-corner' };
  const submitted = { nameEn: 'El Nour', slug: 'el-nour' };
  // nothing made yet: the preview is what is being typed
  assert.deepEqual(previewShop(draft, submitted, false), draft);
  assert.deepEqual(previewShop(draft, null, false), draft);
  // the shop exists: the address on screen is the one the retry will use
  assert.deepEqual(previewShop(draft, submitted, true), submitted);
  assert.deepEqual(previewShop(draft, null, true), draft);
});

test("the function's answers become the sentences the screen shows", () => {
  assert.equal(vendorLoginFailureFrom(403, 'not_admin'), 'notAllowed');
  // a session that ended is its own sentence: asking for permission is the wrong advice
  assert.equal(vendorLoginFailureFrom(401, 'bad_session'), 'sessionExpired');
  assert.equal(vendorLoginFailureFrom(400, 'bad_email'), 'badEmail');
  assert.equal(vendorLoginFailureFrom(400, 'bad_password'), 'badPassword');
  assert.equal(vendorLoginFailureFrom(409, 'owner_exists'), 'ownerExists');
  assert.equal(vendorLoginFailureFrom(409, 'no_login'), 'noLogin');
  assert.equal(vendorLoginFailureFrom(409, 'no_vendor'), 'noVendor');
  assert.equal(vendorLoginFailureFrom(409, 'no_address'), 'noAddress');
  assert.equal(vendorLoginFailureFrom(502, 'create_failed'), 'createFailed');
  assert.equal(vendorLoginFailureFrom(502, 'link_failed'), 'linkFailed');
  assert.equal(vendorLoginFailureFrom(502, 'link_failed_login_kept'), 'loginKept');
  // a 404 is the shop being gone, or the function not being deployed at all
  assert.equal(vendorLoginFailureFrom(404, 'vendor_not_found'), 'noVendor');
  assert.equal(vendorLoginFailureFrom(404, ''), 'notDeployed');
  // anything unread is a plain failure, never a quiet success
  assert.equal(vendorLoginFailureFrom(500, ''), 'failed');
});

test('the answer becomes the pair the panel shows: the address the server made', () => {
  const made = parseVendorLogin(
    { status: 'created', email: 'pizza_corner_2@marketak.internal' },
    'pizza_corner@marketak.internal',
  );
  // the server appended a number, and that is the address the admin hands over
  assert.equal(made.email, 'pizza_corner_2@marketak.internal');
  assert.equal(made.created, true);
  const linked = parseVendorLogin({ status: 'linked', email: 'owner@shop.eg' }, '');
  assert.equal(linked.email, 'owner@shop.eg');
  assert.equal(linked.created, false);
  // an answer with no address falls back to the one the form proposed
  assert.equal(parseVendorLogin({ status: 'created' }, 'x@marketak.internal').email, 'x@marketak.internal');
});
