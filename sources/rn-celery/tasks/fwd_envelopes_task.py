import hashlib
import math
import os
import time
from typing import Dict, Optional, Tuple
from urllib.parse import urlsplit, urlunsplit

import redis
import requests
from event_consumer.conf import settings
from redis.exceptions import RedisError
from requests.exceptions import RequestException


class Config:
    """Config class."""

    RETRY_INTERVAL = int(os.environ.get("RETRY_INTERVAL", 120))
    CACHE_LOCK_EXPIRE = RETRY_INTERVAL / 2
    MAX_RETRIES = int(os.environ.get("MAX_RETRIES", 1000))
    TIMEOUT = int(os.environ.get("TIMEOUT", 30))
    QUEUE = os.environ.get("QUEUE", "converters")
    TASK_QUEUE = "{}-tasks".format(QUEUE)
    REDIS_HOST = os.environ.get(
        "CELERY_BACKEND_URL", "redis://celery-redis"
    ).split("redis://")[-1]
    REDIS_PORT = 6379
    TRUSTED_DOMAIN = (
        os.environ.get("TRUSTED_DOMAIN", "eionet.europa.eu").strip(".").lower()
    )
    FWD_ENDPOINT = os.environ.get("FWD_ENDPOINT", "forwardState")

    CREDENTIALS = {}  # type: Dict[str, Dict[str, str]]
    DEPLOYMENT_MAPPING = {
        "CDR": {
            "DEV": "cdrdev",
            "TEST": "cdrtest",
            "SANDBOX": "cdrsandbox",
            "PROD": "cdr",
        },
        "BDR": {"DEV": "bdr-dev", "TEST": "bdr-test", "PROD": "bdr"},
        "MDR": {"TEST": "mdr-test", "PROD": "mdr"},
    }


# Update settings
app.conf.task_default_queue = Config.TASK_QUEUE
settings.MAX_RETRIES = Config.MAX_RETRIES
settings.BACKOFF_FUNC = lambda x: Config.RETRY_INTERVAL
redis_client = redis.Redis(host=Config.REDIS_HOST, port=Config.REDIS_PORT)


class HTTPNotOKError(Exception):
    """Custom exception for non-200 HTTP responses."""


def json_reply(response):
    # type: (requests.Response) -> dict
    """The JSON object a Reportek call answered with.

    Anything else counts as a failed attempt and raises HTTPNotOKError, so
    the task is retried: an empty body, or an HTML page from Zope or a proxy
    in front of it, such as the login form a rejected login is redirected to
    (the message then names the redirect).
    """
    try:
        info = response.json()
    except ValueError:  # requests' JSONDecodeError is a ValueError
        info = None
    if not isinstance(info, dict):
        where = ""
        if response.history:
            where = " after a redirect from {}".format(
                urlsplit(response.history[0].url or "").path or "?"
            )
        raise HTTPNotOKError(
            "Unexpected answer from {}{}: HTTP {}, {}, {} bytes; "
            "not a JSON object. Re-scheduling".format(
                urlsplit(response.url or "").path,
                where,
                response.status_code,
                response.headers.get("Content-Type", "no content type"),
                len(response.content or b""),
            )
        )
    return info


def load_credentials():
    # type: () -> None
    """Load credentials from environment variables."""
    for prefix, env_mappings in Config.DEPLOYMENT_MAPPING.items():
        for env_key, deployment_name in env_mappings.items():
            user = os.environ.get("{}_{}_USER".format(prefix, env_key), "")
            password = os.environ.get("{}_{}_PASS".format(prefix, env_key), "")

            if user or password:
                Config.CREDENTIALS[deployment_name] = {
                    "USER": user,
                    "PASS": password,
                }


def deployment_of(url):
    # type: (str) -> Optional[str]
    """The deployment with credentials whose host url is on, if any.

    A deployment's credentials go only to <deployment>.<TRUSTED_DOMAIN>.
    """
    try:
        parts = urlsplit(url.strip())
        port = parts.port
    except ValueError:
        return None
    host = (parts.hostname or "").lower()
    suffix = "." + Config.TRUSTED_DOMAIN
    if (
        not Config.TRUSTED_DOMAIN
        or parts.scheme not in ("http", "https")
        or parts.username is not None
        or port is not None
        or not host.endswith(suffix)
    ):
        return None
    deployment = host[: -len(suffix)]
    return deployment if deployment in Config.CREDENTIALS else None


def trusted_url(url):
    # type: (str) -> Optional[str]
    """url over HTTPS if it is on a known deployment's host, else None."""
    if not deployment_of(url):
        return None
    return urlunsplit(("https",) + tuple(urlsplit(url.strip())[1:]))


def get_auth(url):
    # type: (str) -> Tuple[str, str]
    """Credentials for a URL that trusted_url returned."""
    dep_creds = Config.CREDENTIALS[deployment_of(url)]
    return (dep_creds["USER"], dep_creds["PASS"])


def acquire_lock_with_timeout(
    conn, lock_name, acquire_timeout=3, lock_timeout=2
):
    # type: (redis.Redis, str, int, int) -> Optional[str]
    """Acquire a Redis lock with timeout."""
    identifier = "locked"
    lockname = "lock:{}".format(lock_name)
    lock_timeout = int(math.ceil(lock_timeout))

    end = time.time() + acquire_timeout
    while time.time() < end:
        if conn.set(lockname, identifier, ex=lock_timeout, nx=True):
            return identifier
        time.sleep(0.001)

    return False


@app.task(
    autoretry_for=(Exception,),
    max_retries=settings.MAX_RETRIES,
    default_retry_delay=Config.RETRY_INTERVAL,
)
def release_lock(lock_name, identifier):
    # type: (str, str) -> bool
    """Release a Redis lock."""
    unlock_script = """
    if redis.call("get",KEYS[1]) == ARGV[1] then
        return redis.call("del",KEYS[1])
    else
        return 0
    end
    """
    lockname = "lock:{}".format(lock_name)
    unlock = redis_client.register_script(unlock_script)
    return bool(unlock(keys=[lockname], args=[identifier]))


@app.task(
    autoretry_for=(RequestException, RedisError, HTTPNotOKError),
    max_retries=settings.MAX_RETRIES,
    default_retry_delay=Config.RETRY_INTERVAL,
)
def process_envelope(env):
    # type: (str) -> None
    """Process envelope with proper error handling."""
    url = trusted_url(env)
    if not url:
        print("Not a known deployment, abandoning envelope: {}".format(env))
        return

    env_url_hexdigest = hashlib.md5(env.encode("utf-8")).hexdigest()
    lock_id = "{}-lock".format(env_url_hexdigest)

    acquired = acquire_lock_with_timeout(
        redis_client, lock_id, acquire_timeout=1
    )
    if not acquired:
        print("Locked! Already processing: {}".format(env))
        return

    try:
        auth = get_auth(url)
        trigger_url = "{}/{}".format(url, Config.FWD_ENDPOINT)

        # Without this Accept header, forwardState's workitem handling
        # (handle_wk_response) redirects to the envelope page instead of
        # answering with JSON
        response = requests.get(
            trigger_url,
            headers={"Accept": "application/json"},
            auth=auth,
            timeout=Config.TIMEOUT,
        )

        if response.ok:
            info = json_reply(response)
            print("ForwardState response: {}".format(info))

            forwarded = info.get("forwarded")
            triggered = info.get("triggered")
            triggerable = info.get("triggerable")

            if forwarded:
                print(
                    "Successfully forwarded {} for {}".format(forwarded, env)
                )
            if triggered:
                print(
                    "Successfully triggered {} for {}".format(triggered, env)
                )
            if not triggerable:
                print("No more triggerable app for {}".format(env))

        elif response.status_code == 404:
            print(
                "Received: {}. Abandoning envelope: {}".format(
                    response.status_code, env
                )
            )
        else:
            raise HTTPNotOKError(
                "Envelope forwarding failed for: {} with http status code: {}. "
                "Re-scheduling".format(env, response.status_code)
            )

    finally:
        release_lock.signature(
            (lock_id, acquired),
            countdown=2,
            retry=True,
        ).apply_async()


@message_handler(Config.QUEUE)
def handle_env_forwarding(message):
    # type: (str) -> None
    """Handle envelope forwarding messages."""
    try:
        env, countdown = message.split("|")
        print("Should process: {} in {}s".format(env, countdown))
    except ValueError:
        env = message
        countdown = Config.RETRY_INTERVAL
        print("No countdown specified for message: {}".format(message))
        print("Using default countdown: {}s".format(countdown))

    process_envelope.signature(
        (env,),
        countdown=int(countdown),
        retry=True,
    ).apply_async()


# Initialize credentials on module load
load_credentials()
