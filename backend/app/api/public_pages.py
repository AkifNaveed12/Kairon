"""Public home and privacy pages, linked from the Google OAuth consent screen (Branding)."""

from fastapi import APIRouter
from fastapi.responses import HTMLResponse

router = APIRouter(tags=["public"], include_in_schema=False)

CONTACT = "hamzatalwarali712@gmail.com"

_STYLE = (
    "body{font-family:system-ui,sans-serif;max-width:720px;margin:40px auto;padding:0 20px;"
    "line-height:1.6;color:#1f2933}h1{margin-bottom:4px}h2{margin-top:28px}"
)


def _page(title: str, body: str) -> HTMLResponse:
    return HTMLResponse(
        f"<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'>"
        f"<meta name='viewport' content='width=device-width,initial-scale=1'>"
        f"<title>{title}</title><style>{_STYLE}</style></head><body>{body}</body></html>"
    )


@router.get("/")
async def home() -> HTMLResponse:
    return _page(
        "Kairon",
        """
<h1>Kairon</h1>
<p>Kairon is a student planning app. It builds a weekly study schedule around your classes,
routine and existing calendar events, and helps you track progress toward your weekly goals.</p>
<p>If you connect Google Calendar, Kairon reads your events so it never schedules study time on
top of them, and writes the study blocks it plans back to your calendar.</p>
<p><a href="/privacy">Privacy policy</a></p>
""",
    )


@router.get("/privacy")
async def privacy() -> HTMLResponse:
    return _page(
        "Kairon Privacy Policy",
        f"""
<h1>Kairon Privacy Policy</h1>
<p><em>Last updated: 11 December 2026</em></p>

<h2>What we collect</h2>
<p>Your account details (name, email), the goals, tasks, routine and schedule you enter in the app,
and, only if you choose to connect them, data from integrations such as Google Calendar.</p>

<h2>Google Calendar data</h2>
<p>When you connect Google Calendar, Kairon requests the <code>calendar.events</code> permission. We use it to:</p>
<ul>
  <li>read your calendar events, so study sessions are scheduled around your existing commitments;</li>
  <li>create and update the study blocks Kairon plans for you in your calendar.</li>
</ul>
<p>We do not sell Google user data, use it for advertising, or share it with third parties,
and no human reads it except with your permission, for security purposes, or when required by law.</p>
<p>Kairon's use and transfer of information received from Google APIs adheres to the
<a href="https://developers.google.com/terms/api-services-user-data-policy">Google API Services User Data Policy</a>,
including the Limited Use requirements.</p>

<h2>Storage and security</h2>
<p>Data is stored in our hosted database and sent only over encrypted (HTTPS) connections.
OAuth tokens are stored server-side and are never shown in the app.</p>

<h2>Your choices and deletion</h2>
<ul>
  <li>Disconnect Google Calendar at any time from the app's Integrations settings, or revoke access at
      <a href="https://myaccount.google.com/permissions">myaccount.google.com/permissions</a>.</li>
  <li>Delete your account from the app's Profile settings; this removes your data,
      including stored calendar data and tokens.</li>
</ul>

<h2>Contact</h2>
<p>Questions or deletion requests: <a href="mailto:{CONTACT}">{CONTACT}</a></p>
""",
    )
