*** Settings ***
Documentation    Suite 15: Story intros, the ending and the new cycle.
...    Tests that a new player gets the game-start intro (medieval_awakening)
...    before the game, that a build intro opens before its building appears,
...    that a watched intro does not open again, the backend's "seen" endpoint
...    and its one-time migration for players from before intros existed, the
...    ending (space_finale), which only opens from the ANSWER THE SIGNAL button
...    and goes on to the credits and the CONTINUE / NEW CYCLE choice, and the
...    new cycle, which resets the game on the backend and starts the story
...    again from the cycle screen and medieval_awakening.
...    Game states are seeded straight into the test database. A seeded player
...    has seen every intro unless the test says otherwise, and has every
...    achievement already unlocked, so no achievement pop-up gets in the way.
...    The expected credit names are read from the application's own credits
...    file (frontend/src/data/credits.js), so no names are written in this suite.
...    Covers test cases TC16-001 - TC16-016.
...    Precondition: the .env test account exists in the app.
Resource    ../resources/common.robot
Suite Setup    Sign In For Story Tests
Suite Teardown    Clean Up Suite
Test Teardown    Reset Player State    ${USER_ID}


*** Variables ***
# Enough XP for every level requirement and resources for any single building
${MAX_XP}    ${400000}
&{PLENTY}    wood=${5000}    stone=${5000}    food=${5000}
${LAST_STAGE_INDEX}    ${23}

${ANSWER_SIGNAL}      css=[data-testid="base-answer-signal"]
${NEW_CYCLE}          css=[data-testid="base-new-cycle"]
${CREDITS}            css=[data-testid="intro-credits"]
${CREDITS_SKIP}       css=[data-testid="intro-credits-skip"]
${CHOICE}             css=[data-testid="intro-choice"]
${CHOICE_CONTINUE}    css=[data-testid="intro-choice-continue"]
${CHOICE_NEW_CYCLE}   css=[data-testid="intro-choice-new-cycle"]
${CONFIRM}            css=[data-testid="intro-confirm"]
${CONFIRM_START}      css=[data-testid="intro-confirm-start"]
${CONFIRM_CANCEL}     css=[data-testid="intro-confirm-cancel"]
${CYCLE_SCREEN}       css=[data-testid="intro-cycle"]
# The field in the medieval world: the only group drawn with this transform
${FIELD}              css=.base-world-svg g[transform="translate(-85,-80) scale(1.35)"]

# The fields the new cycle resets and the values it resets them to
&{RESET_VALUES}    totalXp=${0}    baseStageIndex=${-1}    streak=${0}    lastActiveDate=${None}


*** Test Cases ***
New player sees the start intro before the game
    [Documentation]    TC16-001. Expected result: a player who has seen no intros
    ...    (seenIntros empty) gets medieval_awakening when the game loads, and the
    ...    game is not shown behind it. SKIP closes it, the game is shown and the
    ...    backend's seenIntros contains medieval_awakening.
    [Tags]    browser    api
    Seed Story Player    seenIntros=${{ [] }}
    Reload
    Wait For Intro    medieval_awakening
    Get Element Count    ${GAME_LOADED}    ==    0
    Click    ${INTRO_SKIP}
    Wait For Elements State    ${INTRO_OVERLAY}    detached    timeout=10s
    Wait For Game To Load
    ${state}=    Get Game State
    Should Contain    ${state}[seenIntros]    medieval_awakening

Build intro opens before its building appears
    [Documentation]    TC16-002. Expected result: with the house built and the level
    ...    and resources for the field, building the field in the browser opens
    ...    medieval_neighbours. The build has happened on the backend, but the
    ...    field is not drawn in the world while the intro is open. After SKIP the
    ...    field appears and medieval_neighbours is marked seen.
    [Tags]    browser    api
    ${seen}=    Intro Ids Except    medieval_neighbours
    Seed Story Player    totalXp=${MAX_XP}    resources=${PLENTY}    baseStageIndex=${2}
    ...    seenIntros=${seen}
    Reload Game
    Get Text    .base-build-label    ==    NEXT: FIELD
    Get Element Count    ${FIELD}    ==    0
    Click    .base-build-button
    Wait For Intro    medieval_neighbours
    ${state}=    Get Game State
    Should Be Equal As Integers    ${state}[baseStageIndex]    3
    Get Element Count    ${FIELD}    ==    0
    Sleep    1s
    Get Element Count    ${FIELD}    ==    0    message=The field appeared while the intro was open
    Click    ${INTRO_SKIP}
    Wait For Elements State    ${INTRO_OVERLAY}    detached    timeout=10s
    Wait For Elements State    ${FIELD}    attached    timeout=5s
    ${state}=    Get Game State
    Should Contain    ${state}[seenIntros]    medieval_neighbours

Watched intro does not open again after a reload
    [Documentation]    TC16-003. Expected result: once medieval_awakening has been
    ...    skipped, reloading the page shows the game straight away and no intro
    ...    opens, and the intro is stored as seen only once.
    [Tags]    browser    api
    Seed Story Player    seenIntros=${{ [] }}
    Reload
    Wait For Intro    medieval_awakening
    Click    ${INTRO_SKIP}
    Wait For Game To Load
    Reload Game
    Sleep    3s
    Get Element Count    ${INTRO_OVERLAY}    ==    0
    ${state}=    Get Game State
    ${count}=    Evaluate    $state['seenIntros'].count('medieval_awakening')
    Should Be Equal As Integers    ${count}    1

Seen endpoint accepts only known intros and stores each once
    [Documentation]    TC16-004. Expected result: POST /api/state/intros/:id/seen
    ...    answers 400 to an unknown id and stores nothing. A known id is stored,
    ...    and a second call for the same id keeps it in the list only once.
    [Tags]    api
    Seed Story Player    seenIntros=${{ [] }}
    FOR    ${unknown}    IN    not_an_intro    __proto__    constructor
        ${response}=    Signed In Request    POST    /api/state/intros/${unknown}/seen
        Should Be Equal As Integers    ${response.status_code}    400    msg=${unknown} was accepted
    END
    ${state}=    Get Game State
    Should Be Empty    ${state}[seenIntros]
    FOR    ${round}    IN RANGE    2
        ${response}=    Signed In Request    POST    /api/state/intros/city_neon/seen
        Should Be Equal As Integers    ${response.status_code}    200
    END
    ${state}=    Get Game State
    Should Be Equal    ${state}[seenIntros]    ${{ ['city_neon'] }}

Intro endpoints need a signed-in player
    [Documentation]    TC16-005. Expected result: the seen and new-cycle endpoints
    ...    answer 401 without a session token and change nothing.
    [Tags]    api    security
    ${before}=    Get Game State
    FOR    ${path}    IN    /api/state/intros/medieval_awakening/seen    /api/state/new-cycle
        ${response}=    POST    ${BACKEND_URL}${path}    expected_status=any
        Should Be Equal As Integers    ${response.status_code}    401    msg=${path} answered ${response.status_code}
    END
    ${after}=    Get Game State
    Should Be Equal    ${after}    ${before}

Migration marks the passed intros seen for a city player
    [Documentation]    TC16-006. Expected result: for a stored game state without
    ...    seenIntros and introsKnown (a player from before intros existed) in the
    ...    middle of the city (the diner built), loading the state marks the
    ...    medieval intros and city_neon seen, but not city_static, city_summit,
    ...    the space intros or space_finale. introsKnown then has every intro id.
    [Tags]    api
    Seed Player State Without Intro Fields    ${USER_ID}    totalXp=${MAX_XP}    baseStageIndex=${10}
    ...    unlockedAchievements=${ALL_ACHIEVEMENTS}
    ${state}=    Get Game State
    ${expected}=    Create List    medieval_awakening    medieval_neighbours    medieval_watchtower    city_neon
    Lists Should Be Equal    ${state}[seenIntros]    ${expected}    ignore_order=${True}
    Lists Should Be Equal    ${state}[introsKnown]    ${INTRO_IDS}    ignore_order=${True}

Migration of a finished game leaves only the ending unseen
    [Documentation]    TC16-007. Expected result: for a stored game state without
    ...    seenIntros with every building built, loading the state marks every
    ...    intro seen except space_finale, which a past player still gets once.
    [Tags]    api
    Seed Player State Without Intro Fields    ${USER_ID}    totalXp=${MAX_XP}
    ...    baseStageIndex=${LAST_STAGE_INDEX}    unlockedAchievements=${ALL_ACHIEVEMENTS}
    ${state}=    Get Game State
    ${expected}=    Intro Ids Except    space_finale
    Lists Should Be Equal    ${state}[seenIntros]    ${expected}    ignore_order=${True}
    Lists Should Be Equal    ${state}[introsKnown]    ${INTRO_IDS}    ignore_order=${True}

Ending does not open by itself
    [Documentation]    TC16-008. Expected result: with the game finished and
    ...    space_finale not yet seen, loading the game opens no intro, not even
    ...    after a few seconds. The build panel offers ANSWER THE SIGNAL and no
    ...    NEW CYCLE button.
    [Tags]    browser
    Seed Finished Game    finale_seen=${False}
    Reload Game
    Sleep    4s
    Get Element Count    ${INTRO_OVERLAY}    ==    0
    Get Element Count    ${CREDITS}    ==    0
    Wait For Elements State    ${ANSWER_SIGNAL}    visible    timeout=5s
    Get Text    ${ANSWER_SIGNAL}    ==    ANSWER THE SIGNAL
    Get Element Count    ${NEW_CYCLE}    ==    0

Answering the signal plays the ending, the credits and the choice
    [Documentation]    TC16-009. Expected result: ANSWER THE SIGNAL opens
    ...    space_finale. Its SKIP goes to the credits, and space_finale is not yet
    ...    marked seen. The credits' SKIP goes to the choice. CONTINUE closes it
    ...    and shows the game with the NEW CYCLE button and without ANSWER THE
    ...    SIGNAL, and space_finale is marked seen on the backend.
    [Tags]    browser    api
    Seed Finished Game    finale_seen=${False}
    Reload Game
    Play Ending To The Credits
    ${state}=    Get Game State
    Should Not Contain    ${state}[seenIntros]    space_finale
    Click    ${CREDITS_SKIP}
    Wait For Elements State    ${CHOICE}    visible    timeout=10s
    Get Element Count    ${CREDITS}    ==    0
    Click    ${CHOICE_CONTINUE}
    Wait For Elements State    ${CHOICE}    detached    timeout=10s
    Wait For Game To Load
    Wait For Elements State    ${NEW_CYCLE}    visible    timeout=5s
    Get Element Count    ${ANSWER_SIGNAL}    ==    0
    ${state}=    Get Game State
    Should Contain    ${state}[seenIntros]    space_finale
    Should Be Equal As Integers    ${state}[baseStageIndex]    ${LAST_STAGE_INDEX}

Building the Command Tower shows World Complete and then the signal
    [Documentation]    TC16-010. Expected result: building the last stage (Command
    ...    Tower) in the browser shows World Complete as usual and opens no intro.
    ...    ANSWER THE SIGNAL is not offered while World Complete is on screen, but
    ...    once it has closed. The ending still does not open by itself.
    [Tags]    browser
    ${seen}=    Intro Ids Except    space_finale
    Seed Story Player    totalXp=${MAX_XP}    resources=${PLENTY}
    ...    baseStageIndex=${{ ${LAST_STAGE_INDEX} - 1 }}    seenIntros=${seen}
    Reload Game
    Get Text    .base-build-label    ==    NEXT: COMMAND TOWER
    Click    .base-build-button
    Wait For Elements State    .worldcomplete-overlay    visible    timeout=5s
    Get Element Count    ${INTRO_OVERLAY}    ==    0
    Get Element Count    ${ANSWER_SIGNAL}    ==    0
    Wait For Elements State    .worldcomplete-overlay    detached    timeout=10s
    Wait For Elements State    ${ANSWER_SIGNAL}    visible    timeout=5s
    Sleep    3s
    Get Element Count    ${INTRO_OVERLAY}    ==    0
    Get Element Count    ${CREDITS}    ==    0

Credits show the game and its makers
    [Documentation]    TC16-011. Expected result: the credits after space_finale show
    ...    the title NIMEONITER and every name of the application's credits list
    ...    (frontend/src/data/credits.js).
    [Tags]    browser
    ${names}=    Credit Names From The App
    Seed Finished Game    finale_seen=${False}
    Reload Game
    Play Ending To The Credits
    Get Text    ${CREDITS}    contains    NIMEONITER
    FOR    ${name}    IN    @{names}
        Get Text    ${CREDITS}    contains    ${name}
    END

New cycle is refused before the game is finished
    [Documentation]    TC16-012. Expected result: POST /api/state/new-cycle answers
    ...    400 when the last building is not built, and the game state stays
    ...    exactly the same.
    [Tags]    api
    ${missions}=    Done Walk Mission
    Seed Story Player    totalXp=${MAX_XP}    resources=${PLENTY}
    ...    baseStageIndex=${{ ${LAST_STAGE_INDEX} - 1 }}    missions=${missions}    streak=${4}
    ${before}=    Get Game State
    ${response}=    Signed In Request    POST    /api/state/new-cycle
    Should Be Equal As Integers    ${response.status_code}    400
    ${after}=    Get Game State
    Should Be Equal    ${after}    ${before}

New cycle resets the game and keeps the known intros
    [Documentation]    TC16-013. Expected result: for a finished game, POST
    ...    /api/state/new-cycle answers 200 and resets XP, resources, buildings,
    ...    tasks, streak, last active date, achievements, the companion's chat and
    ...    the seen intros. cycle goes up by one and introsKnown stays as it was.
    ...    The stored state is the same as the response.
    [Tags]    api
    Seed Finished Game    finale_seen=${True}    cycle=${2}
    ${response}=    Signed In Request    POST    /api/state/new-cycle
    Should Be Equal As Integers    ${response.status_code}    200
    Game Should Be Reset    ${response.json()}    3
    ${state}=    Get Game State
    Game Should Be Reset    ${state}    3

Request body does not change the new cycle
    [Documentation]    TC16-014. Expected result: fields sent in the request body
    ...    (XP, resources, stage, cycle, intros, achievements) are ignored: the
    ...    result is the same reset as without a body.
    [Tags]    api    security
    Seed Finished Game    finale_seen=${True}
    ${body}=    Evaluate
    ...    {'totalXp': 99999, 'resources': {'wood': 999, 'stone': 999, 'food': 999}, 'baseStageIndex': 23, 'cycle': 50, 'introsKnown': [], 'seenIntros': ['space_finale'], 'unlockedAchievements': ['first_task'], 'streak': 30}
    ${response}=    Signed In Request    POST    /api/state/new-cycle    ${body}
    Should Be Equal As Integers    ${response.status_code}    200
    ${state}=    Get Game State
    Game Should Be Reset    ${state}    2

New cycle button asks first and then starts the story again
    [Documentation]    TC16-015. Expected result: after the ending has been seen, the
    ...    NEW CYCLE button opens a confirmation. Cancel closes it and nothing is
    ...    reset. Confirming with Start over resets the game and shows the cycle
    ...    screen (CYCLE 2) without the game behind it, and then
    ...    medieval_awakening, still without the game. After SKIP the game opens
    ...    at the camp.
    [Tags]    browser    api
    Seed Finished Game    finale_seen=${True}
    Reload Game
    Click    ${NEW_CYCLE}
    Wait For Elements State    ${CONFIRM}    visible    timeout=5s
    Click    ${CONFIRM_CANCEL}
    Wait For Elements State    ${CONFIRM}    detached    timeout=5s
    ${state}=    Get Game State
    Should Be Equal As Integers    ${state}[baseStageIndex]    ${LAST_STAGE_INDEX}
    Should Be Equal As Integers    ${state}[totalXp]    ${MAX_XP}
    Should Be Equal As Integers    ${state}[cycle]    1
    Click    ${NEW_CYCLE}
    Wait For Elements State    ${CONFIRM}    visible    timeout=5s
    Click    ${CONFIRM_START}
    Cycle Screen And Start Intro Should Follow    2

Choosing a new cycle after the ending starts the story again
    [Documentation]    TC16-016. Expected result: after the ending and the credits,
    ...    NEW CYCLE in the choice asks for confirmation, and Start over resets the
    ...    game in the same way as the NEW CYCLE button: the cycle screen, then
    ...    medieval_awakening, then the game at the camp.
    [Tags]    browser    api
    Seed Finished Game    finale_seen=${False}
    Reload Game
    Play Ending To The Credits
    Click    ${CREDITS_SKIP}
    Wait For Elements State    ${CHOICE}    visible    timeout=10s
    Click    ${CHOICE_NEW_CYCLE}
    Wait For Elements State    ${CONFIRM}    visible    timeout=5s
    Click    ${CONFIRM_START}
    Cycle Screen And Start Intro Should Follow    2


*** Keywords ***
Sign In For Story Tests
    [Documentation]    Signs the standard test account in and loads the public game
    ...    rules (achievement ids, build stages and intro ids) used by the tests.
    Open Test Browser
    Open New Session
    Sign In
    ${user_id}=    Get Current User Id
    Set Suite Variable    ${USER_ID}    ${user_id}
    ${config}=    GET    ${BACKEND_URL}/api/config
    ${ids}=    Evaluate    [a['id'] for a in $config.json()['achievements']]
    Set Suite Variable    ${ALL_ACHIEVEMENTS}    ${ids}
    Set Suite Variable    ${BUILD_STAGES}    ${config.json()}[buildStages]
    ${intro_ids}=    All Intro Ids
    Set Suite Variable    ${INTRO_IDS}    ${intro_ids}
    Should Be Equal As Integers    ${{ len($BUILD_STAGES) - 1 }}    ${LAST_STAGE_INDEX}

Clean Up Suite
    [Documentation]    Resets the test account's game state and closes the browser.
    Run Keyword And Ignore Error    Reset Player State    ${USER_ID}
    Close Browser

Seed Story Player
    [Documentation]    Seeds the test player with the given fields and every
    ...    achievement already unlocked, so no achievement pop-up or reward gets
    ...    in the way. Every intro is seen unless seenIntros is given.
    [Arguments]    &{fields}
    Seed Player State    ${USER_ID}    unlockedAchievements=${ALL_ACHIEVEMENTS}    &{fields}

Seed Finished Game
    [Documentation]    Seeds a finished game: every building built, XP, resources,
    ...    a completed task, a streak, the companion's chat and every achievement.
    ...    Every intro is seen; space_finale only if finale_seen is true.
    [Arguments]    ${finale_seen}    ${cycle}=${1}
    IF    ${finale_seen}
        ${seen}=    Set Variable    ${INTRO_IDS}
    ELSE
        ${seen}=    Intro Ids Except    space_finale
    END
    ${missions}=    Done Walk Mission
    ${today}=    Today Key
    ${chat}=    Evaluate    [{'role': 'user', 'content': 'Hello', 'ts': 1}, {'role': 'assistant', 'content': 'Hi', 'ts': 2}]
    Seed Story Player    totalXp=${MAX_XP}    resources=${PLENTY}    baseStageIndex=${LAST_STAGE_INDEX}
    ...    missions=${missions}    streak=${5}    lastActiveDate=${today}    chatHistory=${chat}
    ...    seenIntros=${seen}    cycle=${cycle}

Done Walk Mission
    [Documentation]    Returns a list with one completed walk task for today, with
    ...    the catalog's rewards.
    ${walk}=    Catalog Task    walk
    ${today}=    Today Key
    ${missions}=    Evaluate
    ...    [{'id': 1, 'date': $today, 'key': 'walk', 'name': $walk['name'], 'icon': $walk['icon'], 'xp': $walk['xp'], 'resources': $walk['resources'], 'done': True}]
    RETURN    ${missions}

Intro Ids Except
    [Documentation]    Returns every intro id except the given one, in the backend's order.
    [Arguments]    ${left_out}
    ${ids}=    Evaluate    [i for i in $INTRO_IDS if i != $left_out]
    RETURN    ${ids}

Wait For Intro
    [Documentation]    Waits until the given intro is on screen.
    [Arguments]    ${intro_id}
    Wait For Elements State    ${INTRO_OVERLAY}\[data-intro-id="${intro_id}"]    visible    timeout=15s

Play Ending To The Credits
    [Documentation]    Starts the ending with ANSWER THE SIGNAL and skips its scene,
    ...    which goes to the credits.
    Wait For Elements State    ${ANSWER_SIGNAL}    visible    timeout=10s
    Click    ${ANSWER_SIGNAL}
    Wait For Intro    space_finale
    Click    ${INTRO_SKIP}
    Wait For Elements State    ${CREDITS}    visible    timeout=10s
    Get Element Count    ${INTRO_OVERLAY}    ==    0

Credit Names From The App
    [Documentation]    Returns the names of the application's credits list, read
    ...    from frontend/src/data/credits.js next to the frontend build.
    ${path}=    Evaluate    pathlib.Path($FRONTEND_DIST).parent / 'src' / 'data' / 'credits.js'    modules=pathlib
    ${text}=    Evaluate    $path.read_text(encoding='utf-8')
    ${credits}=    Evaluate    $text.split('BUILT_WITH')[0]
    ${names}=    Evaluate    re.findall(r"name:\\s*'([^']+)'", $credits)    modules=re
    Should Not Be Empty    ${names}    msg=No names found in ${path}
    RETURN    ${names}

Game Should Be Reset
    [Documentation]    Checks that a game state is the start of a new cycle: every
    ...    reset field back to its start value, the given cycle number, every
    ...    intro still known and none seen.
    [Arguments]    ${state}    ${cycle}
    FOR    ${field}    ${value}    IN    &{RESET_VALUES}
        Should Be Equal    ${state}[${field}]    ${value}    msg=${field} was not reset
    END
    Should Be Equal    ${state}[resources]    ${{ {'wood': 0, 'stone': 0, 'food': 0} }}
    FOR    ${field}    IN    missions    unlockedAchievements    chatHistory    seenIntros
        Should Be Empty    ${state}[${field}]    msg=${field} was not reset
    END
    Should Be Equal As Integers    ${state}[cycle]    ${cycle}
    Lists Should Be Equal    ${state}[introsKnown]    ${INTRO_IDS}    ignore_order=${True}

Cycle Screen And Start Intro Should Follow
    [Documentation]    After Start over: the cycle screen with the new cycle number is
    ...    shown without the game, the backend state has been reset, then
    ...    medieval_awakening opens, still without the game, and after its SKIP
    ...    the game opens at the camp.
    [Arguments]    ${cycle}
    Wait For Elements State    ${CYCLE_SCREEN}    visible    timeout=10s
    Get Text    .intro-cycle-label    ==    CYCLE ${cycle}
    Get Element Count    ${GAME_LOADED}    ==    0
    Get Element Count    ${CONFIRM}    ==    0
    ${state}=    Get Game State
    Game Should Be Reset    ${state}    ${cycle}
    Wait For Elements State    ${CYCLE_SCREEN}    detached    timeout=15s
    Wait For Intro    medieval_awakening
    Get Element Count    ${GAME_LOADED}    ==    0
    Click    ${INTRO_SKIP}
    Wait For Elements State    ${INTRO_OVERLAY}    detached    timeout=10s
    Wait For Game To Load
    Get Text    .base-world-stage    ==    CAMP
    Get Element Count    ${NEW_CYCLE}    ==    0
    Get Element Count    ${ANSWER_SIGNAL}    ==    0
