# AXP: design reference

For contributors: how AXP works and why. Usage: `guide.md`.

## 1. What it is
An Express.js-style REST framework for ABAP Cloud HTTP Service objects: routes, path parameters, a middleware chain, error handlers, mountable routers. Package `ZAXP` (demo in its sub-package `ZAXP_DEMO`; software component `ZLOCAL`, cloud language version). ACAP (package `ZACAP`, a repository of its own) builds on it; AXP must stand alone.

Clean core: the cloud core is built **entirely with released APIs** (all 32 allowlist objects Level A in `public_cloud` and `btp`, checked with ROSA). Nothing is transported; consumers in another software component would need the C1 release.

## 2. Layers (dependencies point down; only the cloud adapter and the demo handler touch `if_web_http_*`)
| Layer | Contents |
| --- | --- |
| Core | `zif_axp_adapter/request/response/handler/error_handler/next/app/route/app_setup/plugin/before_send/lifecycle/transaction/passive`; `zcl_axp_app`, `_router`, `_route`, `_chain`, `_path_matcher`, `_request`, `_response`, `_method_handler`, `_default_error_handler`, `_transaction`, `zcx_axp_http_error`, `zcx_axp_framework_error` |
| JSON | `zcl_axp_json` (typed, over `/UI2/CL_JSON` with input checks), `zcl_axp_json_tree`, `zcl_axp_json_node` (can be inherited, so that a value can be something else than text: ACAP's raw bytes) |
| Adapter | `zcl_axp_cloud=>serve( setup request response )`, `zcl_axp_adapter_cloud`, `zcl_axp_adapter_fake` (for tests; `bytes` for a binary body) |
| Middleware | `zcl_axp_mw` factory: `request_id`, `logger`, `gzip`, `etag`, body limit and parsers, `auth_scope`, `csrf`, `signature`; `zcl_axp_log_bali`, log object `ZAXP_LOG` |
| Test kit | `zcl_axp_test_client`, `zcl_axp_test_response` |
| Demo (package `ZAXP_DEMO`, not used by the core) | `zcl_axp_demo_http`, `zcl_axp_demo_routes`, `zcl_axp_demo_orders`, `_files`, `_webhook`, HTTP service `ZAXP_DEMO_HTTP`, table entities `ZR_AXPDemoOrder`, `ZR_AXPDemoFile`, `ZR_AXPDemoMark` |

Entry: `if_http_service_extension~handle_request` calls `zcl_axp_cloud=>serve( setup = NEW zcl_my_routes( ) ... )`. The core takes a `zif_axp_adapter`, never web types.

## 3. Decisions (ADR)
| ADR | Decision |
| --- | --- |
| 001 Transactions | The framework never commits. A request that ends with status 400 or more is rolled back (`ROLLBACK WORK`) **before** the response, because ABAP commits before each HTTP response; then the log is written. A component that needs several units in one request (ACAP `$batch`, ADR-005 there) may commit between them and owns their rollback. Not covered: implicit commits (outbound HTTP, RFC, `WAIT`), a handler's own commit. Proven live: a failed POST leaves 0 rows, a successful one 1 |
| 002 CSRF | On by default for every changing request via `CL_HTTP_SERVICE_UTILITY=>HANDLE_CSRF` (released). The platform does not enforce it itself. `csrf_exempt( path )` for callers that cannot fetch a token; webhooks use `zcl_axp_mw=>signature( )` (HMAC-SHA256). `csrf = abap_false` switches it off. Runs before the first non-`zif_axp_passive` handler, so rejected requests are still logged |
| 003 Compression | The platform does not compress; `zcl_axp_mw=>gzip( )` uses `cl_abap_gzip`, opt-in per application |
| 004 JSON | XCO where the SAP cheat sheet offers it (UUID, time, codepage, base64, application log), except typed JSON: `/UI2/CL_JSON` behind `zcl_axp_json` (XCO took 31 ms against 0.9 ms for 100 rows in a fresh request, wrote `abap_bool` as `"X"`, could not read ISO 8601 into `timestampl`). `/UI2/CL_JSON` accepts some bad input, so one sXML pass checks the body against the target type first (400 with `target`) |

## 4. Blocked items
| Need | Result |
| --- | --- |
| Classic ICF handler: `IF_HTTP_EXTENSION`, `IF_HTTP_SERVER`, `IF_HTTP_REQUEST/RESPONSE`, `CL_HTTP_UTILITY` | Blocked (Level C or not in repository). Not built |
| Router cache across requests: `CL_SHM_AREA`, shared memory/buffers | Blocked. Cheap per-request setup, lazy regex compilation |
| Rate limiting (Shared Objects) | Out of v1; later own table and lock object (`CL_ABAP_LOCK_OBJECT_FACTORY`) |
| `CL_ABAP_CONV_IN_CE/OUT_CE` | Blocked; XCO string conversion |
| CORS preflight in AXP | Not an API question: the platform answers `OPTIONS` itself, configure CORS there |
| Generic dynamic `AUTHORITY-CHECK` | Not allowed in ABAP Cloud; the application implements `zif_axp_authorization` |
| Looked blocked, but released | CSRF (released API), `/UI2/CL_JSON` (released), message digest (released), `CX_ABAP_AUTH_CHECK_EXCEPTION` (released, not needed) |

## 5. Findings that shape the code
- **Path:** `~path_info` is URL-decoded and turns `+` into a space; the cloud adapter takes the encoded path from `~request_uri` and decodes parameters once. `~query_string` is encoded.
- **New HTTP service:** must be activated for the node, otherwise 403. HTTP service objects cannot be created by the ADT tools; the user creates them.
- **Exceptions:** only catchable ones become 500; runtime errors dump. A handler that raises after sending, or sends twice, gets 500 and a rollback.
- **Body:** bytes are decoded from the raw data (the platform's `get_text( )` replaces bad bytes silently); non-UTF-8 gives 400.
- **ATC:** use `ABAP_CLOUD_READINESS`. `ABAP_CLOUD_DEVELOPMENT_DEFAULT` checks nothing on the test system.
- **XCO overhead:** more than the classic classes; UUID and time calls run on most requests but cost the same few microseconds as `cl_system_uuid`.
- **`CL_ABAP_TX`:** not used (`save( )` dumps when called twice in a session).
- **Application log:** a saved log costs about 10 ms, so `logger( )` writes status 400 and up by default; entries are kept for rolled-back requests.
- **Parallel work:** `CL_ABAP_PARALLEL` works but starting tasks commits the caller's pending changes.

## 6. Performance (test system)
| Case | Result |
| --- | --- |
| Routing, in-memory, 100 routes | first 375 µs, middle 497 µs, last 582 µs, miss 662 µs; target < 1 ms met (`ltc_benchmark` fails at 1 ms) |
| Server response time (`sap-perf-fesrec`) | `/orders/1` median 19.1 ms with all middleware (18.6 ms without); a bare existing service 18.0 ms |
| JSON, 100 rows of 6 fields | write 823 µs, read 7318 µs including checks (XCO: 57,558 and 84,502); `ltc_speed` fails above 3000 and 20000 |
| gzip | 40 KB body to 130 bytes |

## 7. Open points
- Nothing is tested on BTP until the code is moved there; portability rests on the cloud language version.
- Local objects: no transport; export with abapGit for a backup.
- `ZAXP_DEMO_HTTP` runs in dev mode and the webhook secret is in code: change both before any other use.
- Optional decimals as strings (done inside ACAP with `IEEE754Compatible`). Server-sent events need `IF_HTTP_SERVICE_EXTENSION_SSE`: released on the public cloud, not permitted on the test system.

### Versions
| What | Version | Source |
| --- | --- | --- |
| Test system, and lowest release supported | SAP S/4HANA 2025 FPS00 on premise: ABAP 8.16, kernel 9.16, the language level of cloud release 2508 | [ABAP Release Mapping](https://help.sap.com/docs/abap-cloud/abap-keywords/abap-release-mapping) |
| ABAP language, read up to | ABAP 9.21 (cloud release 2611). 9.17 to 9.21 come on premise with ABAP 8.24 | [ABAP Release News](https://help.sap.com/docs/abap-cloud/abap-keywords/abap-release-news) |
| SAP's plans, read in | December 2026, without the chapter on AI | [ABAP Cloud Roadmap Information](https://help.sap.com/docs/abap-cross-product/roadmap-info/abap-cloud-roadmap-information) |

To bring this up to date: read the release news after the version above and the roadmap again (an item leaves the roadmap for a product once it is delivered there). What makes AXP simpler or closes a gap goes into the table below, with SAP's title, a link and the release. When the lowest release is raised, go through the table: what the new release has can be done. Then change the versions here.

### Technical debt and newer releases
Each row raises the lowest release AXP runs on, so none is done while S/4HANA 2025 is supported. The numbers include test classes. ABAP 8.24 is the on-premise release after S/4HANA 2025.

| What | SAP's item | Available |
| --- | --- | --- |
| **Commits kept out of a request.** A handler's own `COMMIT WORK`, an outbound HTTP call, an RFC or a `WAIT` commits what was written so far, and the rollback of a failed request no longer undoes it (ADR 001). A blocked standard connection could prevent this | [Method for Preventing Commits with `IF_ABAP_SQL_CONNECTION`](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-19): `SET_BLOCK_COMMIT`, on the connection of `CL_ABAP_SQL_CONNECTION_BUILDER=>DEFAULT( )` | Cloud 2605, on premise ABAP 8.24 |
| Conditions without `= abap_true` (part of 80 places) | [Data Objects as Relational Expressions](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-19) | Cloud 2605, on premise ABAP 8.24 |
| No `xsdbool( )` (31 places) | [Boolean Value Expressions](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-21) ([examples](https://github.com/SAP-samples/abap-cheat-sheets/blob/main/37_Logical_Expressions_and_Functions.md#boolean-value-expressions)) | Cloud 2611, on premise ABAP 8.24 |
| The Boolean type instead of `abap_bool` (61 places) | [New ABAP Boolean Datatype B](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#abap) | BTP and Public 2702, S/4HANA 2027 |

To try with `SET_BLOCK_COMMIT`, because SAP's documentation does not say it:
- What a blocked commit does: is it ignored, an exception, or a runtime error? An error is only useful if AXP can answer it with 500.
- Whether the block also covers `COMMIT ENTITIES`, and how it is lifted before the response is sent, which commits.
- It has to be optional: ACAP commits on purpose (`$batch`, background jobs, messages of a refused draft), and so do handlers that use EML.

## 8. SAP objects used (all released; ATC `ABAP_CLOUD_READINESS` clean)
HTTP: `IF_HTTP_SERVICE_EXTENSION`, `IF_WEB_HTTP_REQUEST/RESPONSE`, `CX_WEB_MESSAGE_ERROR`, `CL_WEB_HTTP_UTILITY`, `CL_HTTP_SERVICE_UTILITY`. JSON: `/UI2/CL_JSON`, `CL_SXML_STRING_READER/WRITER`, `IF_SXML*`, `CX_SXML_PARSE_ERROR`. Conversion and hashes: `CL_ABAP_CONV_CODEPAGE`, `CL_ABAP_GZIP`, `CL_ABAP_MESSAGE_DIGEST`, `CL_ABAP_HMAC`. Patterns and types: `CL_ABAP_REGEX`, `CL_ABAP_MATCHER`, RTTI classes, `CL_ABAP_CHAR_UTILITIES`. Utilities: `XCO_CP`, `XCO_CP_CHARACTER`. Logging: `CL_BALI_*`. Tests: `CL_ABAP_UNIT_ASSERT` (not `CL_OSQL_TEST_ENVIRONMENT`: it does not find table entities on the test system).

## 9. Gate for any change
Activate in ADT, run ABAP Unit for all AXP classes, ATC `ABAP_CLOUD_READINESS`, re-check newly used SAP objects (ROSA), keep every object in `ZAXP` with the cloud language version.
