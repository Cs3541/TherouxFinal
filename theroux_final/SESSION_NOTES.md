# Jobs!Jobs!Jobs! — session notes (Dec 14, 2026)

Handoff notes from a working session with Claude. Nothing here has been
compiled or run in Flutter yet — run `flutter pub get`, then do a full
rebuild (not hot reload) the first time.

## What's built

| Area | Files | Notes |
|---|---|---|
| Salary data | `models/data_upload.dart`, `assets/data/Software_Engineer_Salaries_cleaned.csv` | sqflite DB `salaries.db`, **version 4**. CSV loads on first launch (splash screen). |
| Navigation | `main_navigation.dart` | Bottom tabs: Home, Search, Plan, Prep, Settings. |
| Theme | `presenters/apply_settings.dart` | Maroon/gold default; user-changeable, saved with shared_preferences. |
| Splash | `views/splash_screen.dart` | Uses theme colors; loads salary + location data. |
| App Lock | `models/authenticate_user.dart`, `views/lock_screen.dart` | local_auth; optional; relock timing setting. Android/iOS platform files updated. |
| Home | `views/home_screen.dart`, `models/user_profile.dart` | Name, photo, resume upload, LinkedIn link (all persisted). |
| Search | `views/search_screen.dart`, `presenters/data_query.dart`, `presenters/salary_indicators.dart` | Filters: title, company, location, salary range; color-coded $ / house / map icons + legend. |
| Plan | `views/plan_screen.dart`, `views/plan_event_form.dart`, `models/plan_event.dart` | Calendar (table_calendar); purposes Apply/Prepare/Interview/Respond/Followup, each color-coded. |
| Prep | `views/prep_screen.dart`, `models/prep_resource.dart` | Tabs: Resume Tips, Interview Help (Web/Video), Motivation, Stress Management (Spotify/Video). All links verified Dec 2026. |
| Settings | `views/settings_screen.dart` | Theme colors, App Lock, About (designer, developer, data sources). |
| Cost of living | `models/location_cost.dart`, `assets/data/location_cost_of_living.csv` | `locations` table, linked by `salaries.location_id` (FK + index). BEA RPP 2024, metro where possible, else state. |

## Key numbers

- Median salary (posting midpoints): **$118K**
- Median cost of living (BEA RPP, US = 100): **103.6** per posting, **103.1** per location
- 731 postings → 292 locations; 729 have a cost of living value (2 in Puerto Rico have none)

## Decisions worth remembering

- Search map icon: **green = cheaper than national average**, red = more expensive (±5 points = yellow).
- Cost of living uses 2024 for both metro and state (2024 is the latest year with metro figures).
- Hand-assigned locations (suburbs, CT planning regions, two missing states) are recorded in the `note` column of `location_cost_of_living.csv`.

## To do / loose ends

- Delete `lib/models/cost_of_living.dart` (left over from a reverted attempt; unused).
- If you ran a build with the reverted MERIC change, clear the app's data once.
- `main.dart` still contains the unused `MyHomePage` counter demo — safe to delete.
- sqflite needs `sqflite_common_ffi` setup to run on Windows/Linux desktop.
- Ideas raised but not built: show cost of living on search results, cost-of-living-adjusted salary sort, "Add to plan" from a search result, custom US-map icon.
