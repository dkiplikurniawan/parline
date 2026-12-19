# 60-second demo script

For a screen recording or a live walkthrough. Mobile app in mock mode (no backend needed),
then the Streamlit dashboard. All data shown is simulated; say so in the first sentence.

**Setup before recording**

- `cd mobile && flutter run` on an Android emulator or a phone (mock mode is the default).
- Signed out, language set to English, *Simulate offline* off, empty outbox
  (fresh install or Settings → sign out after syncing).
- Dashboard running: `.venv/bin/streamlit run dashboard/app.py`, open on the Forecast
  accuracy tab in a second window.

| Time | Screen | Action | Voice-over |
|---|---|---|---|
| 0:00–0:06 | Login | Point at the disclosure banner. Choose *staff.central* and sign in. | "ParLine, on simulated data for a fictional chain. Store staff count stock; managers approve restocks." |
| 0:06–0:18 | Settings → Inventory | Turn on *Simulate offline*. Open Inventory, search **SKU005**, tap *Count*, enter 9, *Save count*. | "The Wi-Fi drops. The count still saves to the phone, with five seconds to undo, and the pill shows it's pending." |
| 0:18–0:28 | Settings → Inventory | Turn *Simulate offline* off. The count uploads; the SKU005 row shows *Needs review*. Tap *Review*. | "Back online, the outbox uploads. Someone recounted this item meanwhile, so instead of overwriting, the app asks." |
| 0:28–0:34 | Conflict sheet | Tap *Keep my count (9)*. | "I just counted it, so mine wins, recorded as a new event that supersedes the old one." |
| 0:34–0:38 | Settings | Switch language to Indonesian and back. | "The whole app switches language live." |
| 0:38–0:50 | Sign in as *manager.area1* → Overview → branch → item | Open the top branch, then an item's forecast; show the band chart and "Why this number?". | "The manager sees which branch needs attention, the likely demand range, and the reasons behind the order quantity." |
| 0:50–0:60 | Dashboard, Forecast accuracy tab | Point at the 90 % target line and the 7-day coverage chart. | "Backtested on simulated data: with conformal calibration, 7-day demand stayed under the p90 in 91.1 % of windows; the raw model reached 65.9 %." |

**Rules for the recording**

- Read the coverage numbers from the dashboard on screen (they come from
  `backend/artifacts/metrics.json`); do not round them up or add numbers that are not shown.
- Do not mention clients, revenue or real stores. Do not quote usability results: none have
  been measured yet (`[TO_BE_MEASURED]`).
