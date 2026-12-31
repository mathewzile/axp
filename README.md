# AXP

Express-style REST services for ABAP Cloud: routes, path parameters, middleware, error handlers and mountable routers on top of an HTTP Service object.

```abap
METHOD zif_axp_app_setup~setup.
  app->use( zcl_axp_mw=>request_id( ) ).
  app->use( zcl_axp_mw=>logger( ) ).
  app->get( path = `/hello/:name` handler = NEW zcl_my_hello( ) ).
ENDMETHOD.

METHOD zif_axp_handler~handle.
  res->send( |Hello { req->param( `name` ) }| ).
ENDMETHOD.
```

- Middleware for logging, gzip, ETag, body limits, authorization scopes and signed webhooks
- CSRF protection on by default, rollback on every error
- Typed and free-form JSON
- A test client that needs no HTTP

## Requirements

- ABAP for Cloud Development; only released SAP APIs are used
- Tested on SAP S/4HANA on premise, not yet on SAP BTP

## Install

1. Pull this repository with [abapGit](https://abapgit.org) into the package `ZAXP`, in the same software component as your services.
2. Create an HTTP Service in ADT and call AXP in its handler class:

```abap
METHOD if_http_service_extension~handle_request.
  zcl_axp_cloud=>serve( setup    = NEW zcl_my_routes( )
                       request  = request
                       response = response ).
ENDMETHOD.
```

The demo in `ZAXP_DEMO` is optional. It runs in dev mode with a webhook secret in its code: do not use it in production.

## Documentation

- [User guide](docs/guide.md)
- [Design](docs/design.md), for contributors

[ACAP](https://github.com/mathewzile/acap) builds on AXP and serves CDS table entities as OData V4.

## License

[MIT](LICENSE)
