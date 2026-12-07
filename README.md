# Nimeoniter – Robot Framework test suite

This test suite tests the Nimeoniter application automatically. The tests use the application in a browser like a real player and send requests straight to the backend API. Game states are written directly into the test database, so any stage of the game (any level, building or world) can be tested without playing up to it. The TC number of every test matches a test case in the test plan.

The test suite has 15 test suites and 170 tests. A normal run covers 168 tests; the two rate-limit tests (TC03-018 and TC03-019) are run separately with the backend's original limits.

## Test suites

| Test suite | What is tested | Test cases | Tests |
|---|---|---|---|
| 01_authentication | Sign-up, sign-in, session, signing out, Manage account (dark theme, name change), password change, verification code and Clerk telemetry | TC01-001–012, TC01-019 | 13 |
| 02_access_control_api | Every protected route requires a valid session, forged and expired tokens are rejected, players are isolated from each other, extra fields and client rewards are ignored, the token of a deleted player | TC02-001–010, TC02-012 | 11 |
| 03_injection_validation | NoSQL injection, prototype pollution, type confusion, input validation, XSS, oversized and malformed bodies, unknown routes and methods, error messages and rate limits | TC03-001–021 | 22 |
| 04_tasks | Task picker and search, adding, completing, undoing and removing tasks, day navigation, daily progress, the daily limit, persistence and simultaneous requests | TC04-001–018 | 18 |
| 05_economy | XP and resource rewards, undo, level thresholds, level progress bar, resource bar, level-up pop-up, buildings removed by an undo, simultaneous undo, completion and build | TC05-001–011 | 11 |
| 06_building_worlds | Build panel, building, the backend's build rules, stage order, simultaneous builds, world changes, World Complete, the fully built base and the build list | TC06-001–012, TC06-014 | 13 |
| 07_achievements_streak | Achievements and their rewards, cascades, building and streak achievements, pop-up queue, simultaneous completions, the streak and its date validation | TC07-001–012 | 12 |
| 08_companion | The AI companion's user interface, greeting, saved conversation, Advice and Daily challenge, typed questions, prompt injection, conversation limit and outfits | TC08-001–011 | 11 |
| 09_living_world | Time of day, seasons, weather, holidays, holiday decorations and costumes, space conditions and the in-world figure's holiday outfits | TC09-001–006, TC09-008 | 7 |
| 10_popups_loading | Pop-up timing and closing, loading indicator, "Waking up the server", automatic retry of the first load, console errors and CSP violations | TC10-001–007 | 7 |
| 11_account_deletion | Account deletion, the Clerk webhook removing the game state, webhook signature check and signing up again with the same email | TC11-001–004 | 4 |
| 12_accessibility_responsive | Keyboard use (including the task picker and the companion), accessible names, text alternatives, portrait rotate notice, landscape layout, task picker and Clerk windows in landscape, tablet and desktop widths, reduced motion | TC12-001–010 | 11 |
| 13_security_configuration | Backend and frontend security headers, generated .htaccess, CORS, secrets in the frontend build, health route and assets under the sub-path | TC13-001–007 | 7 |
| 14_legal_documents | Terms of Service and Privacy Policy modals from the landing page, direct addresses, the sign-up consent checkbox and the user menu, consent required for sign-up, the app's own sign-up page | TC15-001–007 | 7 |
| 15_story_intros_finale | Story intros (the start intro, a build intro, a watched intro not opening again), the intro seen endpoint and its migration for earlier players, the ending started with ANSWER THE SIGNAL, the credits and the CONTINUE / NEW CYCLE choice, the new cycle endpoint and its confirmation, cycle screen and restarted story | TC16-001–016 | 16 |

TC12-011 (the browser tests on Chromium, Firefox and WebKit) is done by running the browser tests again with another browser (see [Running the tests](#running-the-tests)).

Test cases done by hand or with other tools (for example OWASP ZAP, PageSpeed Insights, npm audit and the consent step of a Google sign-up, TC15-008) are in the test plan and in the Excel workbook.

## Folder structure

```
nimeoniter-robot-tests/
    resources/
        settings.py             reads the settings from the .env file
        common.robot            keywords shared by all test suites
        PlayerStateSeed.py      writes game states into the test database
        ParallelRequests.py     sends requests at exactly the same time (race tests)
        BrowserExtensions.js    simulates a slow or unavailable backend (TC10)
        FrontendBuild.py        reads the frontend build over HTTP (TC13)
    tests/
        01_authentication.robot
        ...
        14_legal_documents.robot
        15_story_intros_finale.robot
    results/                    test results (not in Git)
    .env                        your own settings and credentials (not in Git)
    .env.example                template for the .env file
    README.md
```

## Installation

1. Install Python 3.12 or newer and Node.js.
2. Install the libraries in the root of the test folder:

```
pip install robotframework robotframework-browser robotframework-requests python-dotenv pymongo requests
rfbrowser init
```

`rfbrowser init` installs the browsers (Chromium, Firefox and WebKit) used by the Browser library.

## Settings (.env)

Copy `.env.example` to `.env` and fill in the values. The tests stop at once if a required value is missing.

| Variable | Description |
|---|---|
| APP_URL | The frontend production build served by vite preview, sub-path included, e.g. http://localhost:4173/nimeoniter/ |
| BACKEND_URL | The local backend, e.g. http://localhost:5000 |
| RENDER_BACKEND_URL | The backend on Render, which receives Clerk's webhooks. Needed by the account deletion tests (TC11). |
| TEST_EMAIL | The standard test account's email (a +clerk_test address) |
| TEST_PASSWORD | The standard test account's password. The same password is used for the accounts the tests create. |
| NEW_PASSWORD | The password the password-change test changes to. Make one up, at least 8 characters. |
| CLERK_TEST_CODE | Clerk's test verification code, 424242 |
| TEST_EMAIL_PREFIX | The start of generated test emails, e.g. robot |
| TEST_EMAIL_DOMAIN | The domain of generated test emails, e.g. example.com |
| TEST_MONGODB_URI | Connection string of the test database. The database name must contain "test". |
| FRONTEND_DIST | The frontend build folder (frontend/dist), for the .htaccess test (TC13-003). Optional. |
| BROWSER | chromium, firefox or webkit (lower case) |
| HEADLESS | true = browser hidden, false = browser visible |
| SLOWMO | Slow-down in seconds between actions, e.g. 0.5 |

`.env` is not in version control, because it contains passwords and the database connection string.

## Before running the tests

1. **Standard test account.** Create an account in the app with the `.env` credentials. The email address must contain `+clerk_test`, e.g. `robot+clerk_test@example.com`.
2. **Clerk development instance.** Bot sign-up protection is off in the development instance. In production it stays on. "Require express consent to legal documents" is on (Configure → Legal), with the Terms of Service and Privacy Policy addresses pointing to the local app. The sign-up keyword ticks the consent checkbox when it is shown, and test suite 14 needs it.
3. **Test database.** The local backend's and the Render backend's `MONGODB_URI` point to the same test database as `TEST_MONGODB_URI`. The seed helper refuses to run if the database name does not contain "test", so it can never touch the real database.
4. **Frontend production build.** Build the frontend and start the preview, so the tests run against the same build that is published:

```
npm run build
npm run preview
```

5. **Backend.** Start the local backend. Its `ALLOWED_ORIGIN` must include the preview's address, e.g. `ALLOWED_ORIGIN=http://localhost:5173,http://localhost:4173`.
6. **Rate limits.** The limits are not raised by hand. `run-tests.sh` sets them only for the test backend it starts, with the environment variables `RATE_LIMIT_GENERAL_MAX` and `RATE_LIMIT_AI_MAX`. For the rate-limit tests it starts the backend with the original limits (100 and 20).
7. **Render and the Clerk webhook.** Start the Render backend if you run test suites 01, 02, 03 or 11. They delete test accounts, and the deletion goes through Clerk's webhook to the Render backend. Check in the Clerk dashboard (Webhooks) that the endpoint is enabled: Clerk disables it if deliveries keep failing.
8. **Restart the backend** (`rs`) before every full run, so the rate-limit counters are reset.

## Running the tests

All commands are run from the root of the test folder. `--outputdir` keeps the results of each run in their own folder.

All tests except the rate-limit tests (the main run):

```
python -m robot --exclude rate-limit --outputdir results/chromium tests
```

All tests without the paid AI tests:

```
python -m robot --exclude rate-limit --exclude ai --outputdir results/no-ai tests
```

One test suite:

```
python -m robot --outputdir results/tasks tests/04_tasks.robot
```

The rate-limit tests (TC03-018 and TC03-019). They need the backend's original limits (100 and 20) and a restarted backend:

```
python -m robot --include rate-limit --outputdir results/rate-limit tests
```

The browser tests (93 tests) on Firefox and WebKit (TC12-011). Change `BROWSER` in `.env`, restart the backend and run:

```
python -m robot --include browser --outputdir results/firefox tests
python -m robot --include browser --outputdir results/webkit tests
```

Set `BROWSER=chromium` back afterwards.

Only the tests that failed in an earlier run:

```
python -m robot --rerunfailed results/webkit/output.xml --outputdir results/webkit-rerun tests
```

## Tags

| Tag | Meaning |
|---|---|
| browser | The test uses the application in a browser |
| api | The test sends requests straight to the backend API |
| security | The test tests security |
| ai | The test makes a real OpenAI call and costs money |
| rate-limit | Rate-limit test, run separately with the original limits |

## Results

Every run writes these files into its `--outputdir` folder:

- **report.html:** summary of passed and failed tests
- **log.html:** every step of every test, with a screenshot where a test failed
- **output.xml:** the results in machine-readable form

The `results/` folder is not in version control. When a test finds a bug, keep the results of that run before fixing the bug, so the report can show the situation before and after the fix.

## Test data and cleanup

- Game states are written straight into the test database with `PlayerStateSeed.py`, and each test resets the standard test account to a fresh player afterwards.
- A seeded or reset player has seen every story intro and is on cycle 1, so no intro covers the game. The ending (space_finale) is never seen by default, so the ark's star is always in the night sky; only the ending tests in suite 15 mark it seen. The intro ids come from the backend's `GET /api/config`. Test suite 15 chooses which intros are unseen, and seeds states without the intro fields to test the backend's migration. A new account sees the start intro, which the sign-up keyword skips.
- Most tests start with every achievement already unlocked, so no achievement pop-up or reward gets in the way of what the test measures. The achievement tests choose which achievements stay locked.
- Test suites 01, 02, 03 and 11 create temporary accounts (`robot+clerk_test_...`) and delete them through the app at the end.
- The tests that need a fresh browser session restore the sign-in from a saved session file under `browser/`, which is not in version control.

If a test stops halfway, a warning in the report tells what was left behind. Remove leftovers by hand:
- temporary accounts (`robot+clerk_test_...`) in the Clerk dashboard
- their game states in the test database (collection `playerstates`)

## Common problems

| Problem | Cause and solution |
|---|---|
| The tests stop at once: "These values are missing from the .env file" | Fill in the missing values in `.env`. |
| "BROWSER must be chromium, firefox or webkit" | Write the browser name in lower case. |
| The game never loads, the backend logs a CORS error | The preview's address is missing from the backend's `ALLOWED_ORIGIN`. Add `http://localhost:4173` and restart the backend. |
| Response 429 | A rate limit was reached. Restart the backend and check that the limits are raised. |
| Sign-in stays at "Check your email", or the report warns "Clerk had not sent the code yet" | Clerk did not send the code at once. The tests ask for a new code up to three times. If it keeps failing, wait a moment: Clerk limits how often codes are sent. |
| TC02-010 or TC11-002 fails: the game state is not deleted | The Render backend is asleep or uses another database, or Clerk's webhook endpoint is disabled. Open the Render address in a browser to wake it up and run the test again. In the Clerk dashboard, "No message attempts made yet" means the endpoint is disabled. |
| Test suite 14 fails: the consent checkbox is not found | "Require express consent to legal documents" is off in the Clerk development instance. Turn it on (Configure → Legal). |
| An AI test fails now and then | AI replies vary. Run the test again. If it fails repeatedly, look at the log. |
| TC03-018 or TC03-019 fails | The tests were run with the raised limits. Run them with the original limits. |
| Many WebKit tests time out on a click | Playwright's WebKit on Windows sometimes hangs. Run the failed tests again with `--rerunfailed`. |
| The companion's outfit checks fail around Christmas, Valentine's Day or Easter | The holiday costume replaces the world outfit on those dates. Run those tests on another date. |
| TC13-003 fails: "Set FRONTEND_DIST in the .env file" | Add the path of the frontend's `dist` folder to `.env`. |

## Continuing the testing

This test suite covers the application's current features: the Medieval/Wilderness, Modern City and Space Colony worlds, the economy, achievements, the AI companion, the living world, the legal documents and security. When new features are added, the test plan is updated and tests are added for them, for example:

- **New tasks, buildings or worlds:** the catalog, build list and world change tests
- **New holidays or world events:** the living world tests
- **Changes to the AI companion:** its restrictions, so that it still never changes the game state
- **Production environment:** the same browser tests against the published application

New tests are added after the existing numbers of a test suite or as test suites of their own (e.g. 15_events). At the same time the whole test suite is run again, to make sure the new features do not break what already worked.