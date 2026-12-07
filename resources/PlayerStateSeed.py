"""Player-state seed helper for the Nimeoniter Robot Framework tests.

Writes a known game state for a test user directly into the TEST database, so
building, world-change and World Complete tests don't need hundreds of
completed tasks. This is part of the test suite, not the application.

Safety: the helper refuses to run unless the database name in
TEST_MONGODB_URI contains "test", so it can never touch the real database.

Story intros: a seeded or reset player has seen every story intro, so no
intro covers the game in tests that are not about intros. The ending
(space_finale, playsAfterBuild) is never seen by default, so the ark's star
is always in the night sky; a finished game offers ANSWER THE SIGNAL, which
never opens by itself. Only the ending tests mark it seen. introsKnown
holds every intro id and cycle is 1. Everything comes from the backend's
GET /api/config, fetched once. A
test can give seenIntros, introsKnown or cycle itself, or seed a document
without the intro fields at all (Seed Player State Without Intro Fields) to
test the backend's migration.
"""

import sys
from pathlib import Path

import requests
from pymongo import MongoClient
from robot.api.deco import keyword, library

# settings.py is in the same folder as this file
sys.path.insert(0, str(Path(__file__).resolve().parent))
from settings import BACKEND_URL, TEST_MONGODB_URI  # noqa: E402

# Mongoose stores the PlayerState model in the "playerstates" collection
COLLECTION = "playerstates"

# The same defaults as backend/models/PlayerState.js
DEFAULT_STATE = {
    "totalXp": 0,
    "resources": {"wood": 0, "stone": 0, "food": 0},
    "baseStageIndex": -1,
    "missions": [],
    "streak": 0,
    "lastActiveDate": None,
    "chatHistory": [],
    "unlockedAchievements": [],
}

# Story intro fields that are not set from DEFAULT_STATE: seenIntros and
# introsKnown come from the backend's intro list, cycle starts at 1
INTRO_FIELDS = ("seenIntros", "introsKnown")


@library(scope="GLOBAL")
class PlayerStateSeed:
    def __init__(self):
        self._client = None
        self._db = None
        self._config_cache = None

    def _config(self):
        """The backend's public game rules, fetched once from GET /api/config."""
        if self._config_cache is None:
            response = requests.get(f"{BACKEND_URL}/api/config", timeout=15)
            response.raise_for_status()
            self._config_cache = response.json()
        return self._config_cache

    def _all_intro_ids(self):
        """Every intro id in the backend's order."""
        return [intro["id"] for intro in self._config()["intros"]]

    def _story_intro_ids(self):
        """Every intro except the ending (playsAfterBuild). The ending is never
        seen by default: the player starts it only after the last build, and
        once it is seen the ark's star is gone from the sky, which only the
        ending tests want."""
        return [intro["id"] for intro in self._config()["intros"] if not intro.get("playsAfterBuild")]

    def _state_with(self, fields):
        """A fresh player who has seen every story intro but not the ending,
        with the given fields on top."""
        state = dict(DEFAULT_STATE)
        state.update(fields)
        state.setdefault("seenIntros", self._story_intro_ids())
        state.setdefault("introsKnown", self._all_intro_ids())
        state.setdefault("cycle", 1)
        return state

    def _collection(self):
        if self._db is None:
            self._client = MongoClient(TEST_MONGODB_URI, serverSelectionTimeoutMS=10000)
            db = self._client.get_default_database()
            if "test" not in db.name.lower():
                raise RuntimeError(
                    f"TEST_MONGODB_URI points to database '{db.name}'. The seed "
                    "helper only runs against a database whose name contains 'test'."
                )
            self._db = db
        return self._db[COLLECTION]

    @keyword
    def reset_player_state(self, user_id):
        """Resets the user's game state to a fresh player who has seen every
        intro (creates it if missing)."""
        self._collection().update_one(
            {"clerkUserId": user_id},
            {"$set": self._state_with({}), "$setOnInsert": {"clerkUserId": user_id}},
            upsert=True,
        )

    @keyword
    def seed_player_state(self, user_id, **fields):
        """Starts from a fresh player who has seen every intro and sets the
        given fields.

        Example: ``Seed Player State    ${user_id}    totalXp=${300}    baseStageIndex=${0}``
        Nested values (resources, missions, chatHistory) are passed as
        dictionaries and lists. seenIntros, introsKnown and cycle can be given
        to replace the defaults (every intro seen and known, cycle 1).
        """
        self._collection().update_one(
            {"clerkUserId": user_id},
            {"$set": self._state_with(fields), "$setOnInsert": {"clerkUserId": user_id}},
            upsert=True,
        )

    @keyword
    def seed_player_state_without_intro_fields(self, user_id, **fields):
        """Like Seed Player State, but the stored document has no seenIntros
        and no introsKnown at all, like a player from before intros existed.
        Used to test the backend's one-time intro migration."""
        state = self._state_with(fields)
        for name in INTRO_FIELDS:
            state.pop(name, None)
        self._collection().update_one(
            {"clerkUserId": user_id},
            {
                "$set": state,
                "$unset": {name: "" for name in INTRO_FIELDS},
                "$setOnInsert": {"clerkUserId": user_id},
            },
            upsert=True,
        )

    @keyword
    def all_intro_ids(self):
        """Returns every intro id in the backend's order (GET /api/config)."""
        return self._all_intro_ids()

    @keyword
    def get_player_state_from_database(self, user_id):
        """Returns the user's game state document, or None if there is none."""
        doc = self._collection().find_one({"clerkUserId": user_id}, {"_id": 0})
        return doc

    @keyword
    def count_player_states(self, user_id):
        """Returns how many game state documents the user has (should be 0 or 1)."""
        return self._collection().count_documents({"clerkUserId": user_id})

    @keyword
    def delete_player_state(self, user_id):
        """Deletes the user's game state. Used for cleanup if a test fails."""
        self._collection().delete_one({"clerkUserId": user_id})

    @keyword
    def player_state_should_not_exist(self, user_id):
        """Fails if the user still has a game state in the test database."""
        count = self.count_player_states(user_id)
        if count:
            raise AssertionError(f"Game state for {user_id} still exists in the test database")