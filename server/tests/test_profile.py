"""GET_MY_PROFILE and UPDATE_PROFILE end to end, on tripshare_test."""

import pytest

from tests.tls_client import message


async def sign_up(client, username="dana", email="dana@example.com") -> str:
    """Register and log in; return the session token."""
    await client(message("REGISTER", username=username, email=email, password="secret123"))
    logged_in = await client(message("LOGIN", email=email, password="secret123"))
    return logged_in["data"]["session_token"]


@pytest.fixture
async def token(client) -> str:
    return await sign_up(client)


async def my_profile(client, token) -> dict:
    return (await client(message("GET_MY_PROFILE", token=token)))["data"]


async def update(client, token, **fields) -> dict:
    return await client(message("UPDATE_PROFILE", token=token, **fields))


# ---------- GET_MY_PROFILE ----------


async def test_profile_has_counts_and_visited_countries(client, token):
    data = await my_profile(client, token)
    assert data["counts"] == {"trips": 0, "followers": 0, "following": 0}
    assert data["visited_countries"] == []
    assert data["profile"]["display_name"] == "dana"


# ---------- UPDATE_PROFILE: what changes ----------


async def test_change_only_the_display_name(client, token):
    await update(client, token, bio="Hello")
    response = await update(client, token, display_name="Dana Levi")

    assert response["status"] == "SUCCESS"
    profile = response["data"]["profile"]
    assert profile["display_name"] == "Dana Levi"
    assert profile["bio"] == "Hello"  # not sent, so not changed
    assert profile["username"] == "dana"


async def test_the_change_is_saved(client, token):
    await update(client, token, display_name="Dana Levi", bio="Travel addict")

    profile = (await my_profile(client, token))["profile"]
    assert profile["display_name"] == "Dana Levi"
    assert profile["bio"] == "Travel addict"
    # LOGIN also returns the new name.
    logged_in = await client(message("LOGIN", email="dana@example.com", password="secret123"))
    assert logged_in["data"]["user"]["display_name"] == "Dana Levi"


@pytest.mark.parametrize("empty", [None, "", "   \n  "])
async def test_null_or_blank_bio_clears_it(client, token, empty):
    await update(client, token, bio="Hello")
    response = await update(client, token, bio=empty)
    assert response["data"]["profile"]["bio"] is None


async def test_spaces_around_name_and_bio_are_trimmed(client, token):
    response = await update(client, token, display_name="  Dana  ", bio="\n Hi there \n")
    profile = response["data"]["profile"]
    assert profile["display_name"] == "Dana"
    assert profile["bio"] == "Hi there"


async def test_a_bio_may_have_line_breaks(client, token):
    response = await update(client, token, bio="Line one\nLine two")
    assert response["data"]["profile"]["bio"] == "Line one\nLine two"


async def test_private_and_back_to_public(client, token):
    response = await update(client, token, account_type="private")
    assert response["data"]["profile"]["account_type"] == "private"
    response = await update(client, token, account_type="public")
    assert response["data"]["profile"]["account_type"] == "public"


async def test_the_longest_allowed_values(client, token):
    response = await update(client, token, display_name="a" * 50, bio="b" * 300)
    assert response["status"] == "SUCCESS"


async def test_only_my_own_profile_changes(client, token):
    other = await sign_up(client, username="maya", email="maya@example.com")
    await update(client, token, display_name="Dana Levi")
    assert (await my_profile(client, other))["profile"]["display_name"] == "maya"


# ---------- UPDATE_PROFILE: errors ----------


@pytest.mark.parametrize(
    "fields",
    [
        {"display_name": ""},
        {"display_name": "    "},
        {"display_name": "a" * 51},
        {"display_name": "Dana\nLevi"},
        {"display_name": "Dana\x00"},
        {"bio": "b" * 301},
        {"account_type": "PRIVATE"},
        {"account_type": "secret"},
    ],
    ids=["empty name", "blank name", "long name", "newline", "null char",
         "long bio", "uppercase type", "unknown type"],
)
async def test_a_broken_rule_is_106(client, token, fields):
    response = await update(client, token, **fields)
    assert response["error"]["code"] == 106


@pytest.mark.parametrize(
    "fields",
    [
        {"display_name": 5},
        {"display_name": None},  # a name can't be cleared
        {"bio": 12},
        {"account_type": None},
        {"account_type": True},
    ],
    ids=["number name", "null name", "number bio", "null type", "bool type"],
)
async def test_a_wrong_type_is_102(client, token, fields):
    response = await update(client, token, **fields)
    assert response["error"]["code"] == 102


async def test_nothing_to_change_is_102(client, token):
    assert (await update(client, token))["error"]["code"] == 102


async def test_username_and_email_cannot_be_changed_here(client, token):
    # Not profile fields: ignored, so nothing is left to change.
    response = await update(client, token, username="hacker", email="x@example.com")
    assert response["error"]["code"] == 102
    assert (await my_profile(client, token))["profile"]["username"] == "dana"


async def test_one_bad_field_changes_nothing(client, token):
    response = await update(client, token, display_name="Dana Levi", bio="b" * 301)
    assert response["error"]["code"] == 106
    assert (await my_profile(client, token))["profile"]["display_name"] == "dana"


async def test_update_needs_a_token(client):
    response = await client(message("UPDATE_PROFILE", display_name="x"))
    assert response["error"]["code"] == 204
