# AXP: Express-style REST services in ABAP Cloud

Routes, path parameters, a middleware chain, error handlers and mountable routers for HTTP Service objects. Written in ABAP for Cloud Development, package `ZAXP`. Design and test results: [design](design.md).

## Quick start

Create an HTTP Service in ADT. Its handler class:

```abap
METHOD if_http_service_extension~handle_request.
  zcl_axp_cloud=>serve( setup    = NEW zcl_my_routes( )
                       request  = request
                       response = response ).
ENDMETHOD.
```

The routes (`zcl_my_routes` implements `zif_axp_app_setup`):

```abap
METHOD zif_axp_app_setup~setup.
  app->use( zcl_axp_mw=>request_id( ) ).
  app->use( zcl_axp_mw=>logger( ) ).
  app->get( path = `/hello/:name` handler = NEW zcl_my_hello( ) ).
ENDMETHOD.
```

A handler (implements `zif_axp_handler`):

```abap
METHOD zif_axp_handler~handle.
  res->send( |Hello { req->param( `name` ) }| ).
ENDMETHOD.
```

Setup runs on every request, because HTTP services keep nothing between requests. Keep it cheap.

## Routing

```abap
app->get( path = `/orders/:id(\d+)` handler = NEW zcl_read( ) ).   " constrained parameter
app->get( path = `/search/:term?`   handler = NEW zcl_search( ) ). " optional parameter
app->get( path = `/static/*`        handler = NEW zcl_static( ) ). " wildcard, req->param( `0` )

app->route( `/items` )->get( NEW zcl_list( ) )->post( NEW zcl_create( ) ).
app->post( path = `/items` handlers = VALUE #( ( NEW zcl_check( ) ) ( NEW zcl_create( ) ) ) ).
app->get( path = `/report` handler = zcl_axp=>method( obj = me meth = `report` ) ).
```

A method registered with `zcl_axp=>method` is public and imports `req`, `res` and optionally `next`.

Routes run in the order registered. HEAD uses the GET route, OPTIONS answers with `Allow`, a known path with another method is 405, anything else 404.

| In a handler | Effect |
| --- | --- |
| `res->...` | Responds. Sending twice is an error |
| `next->call( )` | Passes on to the next match |
| `next->fail( error )` | Goes to the error handlers, as does raising |
| `next->skip_route( )` | Skips the remaining handlers of this route |

`app->param( name = `id` handler = ... )` runs a handler once before the first route that has the parameter.

## Request and response

```abap
req->param( `id` ).   req->query( `q` ).   req->header( `accept-language` ).
req->body_text( ).    req->body_binary( ). req->form( `field` ).
req->set_data( key = `user` value = REF #( user ) ).   " pass values down the chain

res->status( 201 )->set( name = `location` value = `items/1` )->json( item ).
res->send_binary( content ).
res->redirect( `https://example.org` ).
```

Content negotiation, 406 if the client accepts none of the offers:

```abap
IF res->format( VALUE #( ( `application/json` ) ( `text/csv` ) ) ) = `text/csv`.
```

## JSON

Typed: `ORDER_ID` is `orderId`, `abap_bool` is `true`/`false`. A body that does not fit the target is a 400.

```abap
req->body_json( CHANGING data = order ).   " fields the body omits keep their value
res->json( order ).
```

Without a fixed structure:

```abap
DATA body TYPE REF TO zif_axp_json_node.
req->body_json( CHANGING data = body ).
DATA(name) = body->get( `name` )->as_string( ).   " 400 if missing or not a string
res->json( zcl_axp_json_tree=>object( )->set( name = `hello` value = zcl_axp_json_tree=>text( name ) ) ).
```

## Errors

Raise `zcx_axp_http_error`, from its factories or its constructor:

```abap
RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No order { id }| ).
```

The response has the OData v4 error shape. Other exceptions become a 500 with a generic message; the text goes to the log. `app->use_error( ... )` registers your own handler.

## Transactions

The framework does not commit on its own. The server commits when the response is sent, so **on any error (status 400 and up) the framework rolls back first**. What is already committed stays:

- An HTTP call to another system, an RFC or a `WAIT` commits implicitly. Make such calls before your writes, or accept that the writes remain.
- `COMMIT WORK` and `COMMIT ENTITIES` are final. With EML nothing is saved without `COMMIT ENTITIES`, so make it the last step.

Do not call `cl_abap_tx=>save( )` for plain SQL: a second call in one session dumps.

## Middleware

Register in this order; use only what you need.

| Factory (`zcl_axp_mw=>`) | Does |
| --- | --- |
| `request_id( )` | `x-request-id` |
| `logger( level sink )` | Application log `ZAXP_LOG`; by default status 400 and up. About 10 ms per logged request |
| `gzip( min_bytes )` | Compresses; register before `etag` |
| `etag( )` | `ETag` and 304 |
| `body_limit( )`, `json_body( )`, `urlencoded_body( )` | 413, 415, 400; form fields |
| `auth_scope( authorization )` | 403. You implement `zif_axp_authorization` with your `AUTHORITY-CHECK` |
| `csrf( )` | Only for applications created with `csrf = abap_false`; see below |
| `signature( secret header )` | 401 unless the body is signed (HMAC-SHA256 in hex); for webhooks |

There is no CORS middleware: the platform answers preflight requests itself. Configure CORS there.

`app->use( path = `/admin` handler = ... )` limits any middleware to a path.

## CSRF protection

On by default: every POST, PUT, PATCH and DELETE needs the platform's token, on every route, subtree and mounted router. A client sends a GET with `X-CSRF-Token: Fetch`, then returns the token and the session cookie with each change. A rejected request is a 403, and `request_id` and `logger` still see it.

A caller that cannot fetch a token needs another proof of origin. Exempt its path (the full path, matched as a route is) and check a signature:

```abap
app->csrf_exempt( `/webhook` ).
app->post( path     = `/webhook`
           handlers = VALUE #( ( zcl_axp_mw=>signature( secret ) ) ( NEW zcl_my_receiver( ) ) ) ).
```

The sender signs the raw body; `x-signature` (or the header you name) holds the hex digest, with or without `sha256=`. A captured call can be repeated, so make the receiver idempotent. SAP logon is still required.

`zcl_axp_cloud=>serve( ... csrf = abap_false )` switches the protection off. Do that only if no caller sends credentials that a browser would add by itself: cookies, basic authentication and client certificates all count.

Your own middleware that only observes may implement `zif_axp_passive` to run before the check. Never mark a handler that changes data.

## Mounting and extensions

```abap
app->mount( path = `/orders` router = NEW zcl_order_routes( ) ). " a router with its own middleware
app->subtree( path = `/files` handler = NEW zcl_files( ) ).      " one handler for everything below
app->install( NEW zcl_my_plugin( ) ).                           " zif_axp_plugin~install( app )
app->lifecycle( listener ).                                     " zif_axp_lifecycle
```

`zif_axp_lifecycle` has `on_request_start`, `on_before_send` and `on_request_end`. Register listeners on the application, not in a mounted router.

Routes can be described. Nothing enforces the description; it feeds the listing and, later, API metadata.

```abap
app->get( path = `/orders` handler = h meta = VALUE #( summary = `List orders` tags = VALUE #( ( `orders` ) ) ) ).
```

With `serve( ... dev_mode = abap_true )`, `GET /_routes` lists all routes and 500 responses show the exception text. Not for production.

## Testing

No HTTP needed:

```abap
DATA(client) = NEW zcl_axp_test_client( app_setup = NEW zcl_my_routes( ) ).
client->get( `/hello/Ada` )->expect_status( 200 )->expect_body( `Hello Ada` ).
client->post( url = `/items` body = `{}` )->expect_status( 201 ).
```

A raw binary body goes through `ZCL_AXP_ADAPTER_FAKE` (`bytes`). The test client sends a CSRF token that passes; create it with `csrf_token = abap_false` to test the protection. Use `cl_osql_test_environment` for DDIC tables. It does not find table entities on the S/4HANA system used for testing: there, write to the real entity and roll back in `teardown`. Pass your own `transaction` double so that a failed request does not roll back test data.

## Demo (`ZAXP_DEMO_HTTP`, package `ZAXP_DEMO`)

| Path | Shows | Class |
| --- | --- | --- |
| `/orders`, `/orders/:id` | Create, read, update, delete | `zcl_axp_demo_orders` |
| `/files/:name` | Upload (`PUT` the raw file) and download | `zcl_axp_demo_files` |
| `/webhook` | Signed calls, exempt from CSRF | `zcl_axp_demo_webhook` |
| `/report`, `/anything/*`, `/tree`, `/echo` | Negotiation, subtree, JSON | `zcl_axp_demo_routes` |
| `/_routes` | Route listing | |

The demo runs in dev mode and its webhook secret is in the code. Do not use either in production. Nothing in `ZAXP` depends on the demo, so you can leave the package out. A webhook caller still has to log on to SAP.

## Limits

- Request and response bodies are held in memory as a whole; the default body limit is 1 MB. Keep very large files in an object store.
- No multipart parsing: upload the file as the whole body.
- JSON numbers in exponent notation are rejected by typed JSON.
- Uploaded content is returned as an attachment on purpose; do not serve it inline.

## Objects for the C1 release

Not needed when AXP is in the software component of your own code (recommended). Otherwise:

- To use: `ZCL_AXP_CLOUD`, `ZCL_AXP`, `ZCL_AXP_MW`, `ZCL_AXP_JSON`, `ZCL_AXP_JSON_TREE`, `ZCX_AXP_HTTP_ERROR`
- To implement: `ZIF_AXP_APP_SETUP`, `ZIF_AXP_HANDLER`, `ZIF_AXP_ERROR_HANDLER`, `ZIF_AXP_PLUGIN`, `ZIF_AXP_LIFECYCLE`, `ZIF_AXP_BEFORE_SEND`, `ZIF_AXP_AUTHORIZATION`, `ZIF_AXP_LOG_SINK`, `ZIF_AXP_PASSIVE`, `ZIF_AXP_TRANSACTION`
- What you are handed: `ZIF_AXP_APP`, `ZIF_AXP_ROUTE`, `ZIF_AXP_NEXT`, `ZIF_AXP_REQUEST`, `ZIF_AXP_RESPONSE`, `ZIF_AXP_JSON_NODE`, `ZIF_AXP_ADAPTER`
- For unit tests: `ZCL_AXP_TEST_CLIENT`, `ZCL_AXP_TEST_RESPONSE`
- Only when ACAP is in another component than AXP: `ZCL_AXP_ADAPTER_FAKE`, `ZCL_AXP_REQUEST`
