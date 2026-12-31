CLASS zcl_axp_app DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! csrf: every changing request needs the platform's token, except on paths given to
    "! app->csrf_exempt( ). Switch off only where callers do not send cookies or other
    "! credentials a browser would add by itself.
    CLASS-METHODS create
      IMPORTING setup         TYPE REF TO zif_axp_app_setup OPTIONAL
                dev_mode      TYPE abap_bool DEFAULT abap_false
                csrf          TYPE abap_bool DEFAULT abap_true
                transaction   TYPE REF TO zif_axp_transaction OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_app.

    METHODS constructor
      IMPORTING setup       TYPE REF TO zif_axp_app_setup OPTIONAL
                dev_mode    TYPE abap_bool DEFAULT abap_false
                csrf        TYPE abap_bool DEFAULT abap_true
                transaction TYPE REF TO zif_axp_transaction OPTIONAL.

    "! The root router, for registering routes without a setup class
    METHODS routes
      RETURNING VALUE(result) TYPE REF TO zif_axp_app.

    "! Runs the setup and the pipeline for one request and writes the response
    METHODS handle
      IMPORTING adapter TYPE REF TO zif_axp_adapter.

  PRIVATE SECTION.
    DATA setup TYPE REF TO zif_axp_app_setup.
    DATA router TYPE REF TO zcl_axp_router.
    DATA dev_mode TYPE abap_bool.
    DATA transaction TYPE REF TO zif_axp_transaction.
    DATA csrf TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_app IMPLEMENTATION.

  METHOD create.
    result = NEW #( setup = setup dev_mode = dev_mode csrf = csrf transaction = transaction ).
  ENDMETHOD.


  METHOD constructor.
    me->setup = setup.
    me->dev_mode = dev_mode.
    me->csrf = csrf.
    me->transaction = COND #( WHEN transaction IS BOUND THEN transaction
                              ELSE NEW zcl_axp_transaction( ) ).
    router = NEW #( ).
  ENDMETHOD.


  METHOD routes.
    result = router.
  ENDMETHOD.


  METHOD handle.
    DATA(req) = NEW zcl_axp_request( adapter ).
    DATA(res) = NEW zcl_axp_response( req ).
    DATA listeners TYPE zcl_axp_router=>ty_listeners.
    DATA(error_handler) = NEW zcl_axp_default_error_handler( dev_mode ).
    DATA(state) = NEW zcl_axp_chain=>ty_state( ).

    TRY.
        IF setup IS BOUND.
          setup->setup( router ).
          CLEAR setup.
        ENDIF.
        IF dev_mode = abap_true.
          router->zif_axp_app~get( path = `/_routes` handler = NEW lcl_route_list( router ) ).
        ENDIF.

        " registered before any middleware hook, so these run last and see the final response
        listeners = router->get_listeners( ).
        LOOP AT listeners INTO DATA(listener).
          res->zif_axp_response~on_before_send( NEW lcl_before_send( listener ) ).
        ENDLOOP.
        LOOP AT listeners INTO listener.
          listener->on_request_start( req = req res = res ).
        ENDLOOP.

        state->csrf_pending = xsdbool( csrf = abap_true
                                       AND router->is_csrf_exempt( req->zif_axp_request~get_path( ) ) = abap_false ).

        DATA(chain) = NEW zcl_axp_chain( router        = router
                                         req           = req
                                         res           = res
                                         error_handler = error_handler
                                         state         = state ).
        chain->zif_axp_next~call( ).

        IF state->unhandled = abap_true.
          DATA(half_built) = res.
          res = NEW zcl_axp_response( req ).
          res->adopt( half_built ).
          error_handler->zif_axp_error_handler~handle_error(
            error = zcx_axp_http_error=>internal( message = `The request failed after the response was written` )
            req   = req
            res   = res
            next  = chain ).
        ELSEIF res->zif_axp_response~is_finished( ) = abap_false.
          " a handler returned without responding and without calling next( )
          error_handler->zif_axp_error_handler~handle_error(
            error = zcx_axp_http_error=>internal( message = `No response was sent` )
            req   = req
            res   = res
            next  = chain ).
        ENDIF.
      CATCH cx_root INTO DATA(error).
        state->failed = abap_true.
        DATA(broken) = res.
        res = NEW zcl_axp_response( req ).
        res->adopt( broken ).
        error_handler->zif_axp_error_handler~handle_error(
          error = error
          req   = req
          res   = res
          next  = NEW zcl_axp_chain( router        = VALUE #( )
                                     req           = req
                                     res           = res
                                     error_handler = error_handler
                                     state         = state ) ).
    ENDTRY.

    " must happen before the response is sent, which commits implicitly
    IF state->failed = abap_true OR res->zif_axp_response~get_status( ) >= 400.
      transaction->rollback( ).
    ENDIF.

    " after the rollback, so that what a hook writes (the log) is kept
    TRY.
        res->run_hooks( req ).
      CATCH cx_root INTO DATA(hook_error).
        transaction->rollback( ).
        res = NEW zcl_axp_response( ).
        error_handler->zif_axp_error_handler~handle_error(
          error = hook_error
          req   = req
          res   = res
          next  = NEW zcl_axp_chain( router        = VALUE #( )
                                     req           = req
                                     res           = res
                                     error_handler = error_handler
                                     state         = state ) ).
    ENDTRY.

    res->flush( adapter   = adapter
                omit_body = xsdbool( req->zif_axp_request~get_method( ) = `HEAD` ) ).

    LOOP AT listeners INTO listener.
      TRY.
          listener->on_request_end( req = req res = res ).
        CATCH cx_root ##NO_HANDLER.
          " the response is already on its way
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
