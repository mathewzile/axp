"! One instance per request. Each next( ) runs the next matching layer.
CLASS zcl_axp_chain DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_next.

    " shared by a chain and the chains of its mounted routers
    TYPES:
      BEGIN OF ty_state,
        failed         TYPE abap_bool,
        unhandled      TYPE abap_bool,
        csrf_pending   TYPE abap_bool,
        method_matched TYPE abap_bool,
        allowed        TYPE string_table,
        called_params  TYPE string_table,
      END OF ty_state.

    METHODS constructor
      IMPORTING router        TYPE REF TO zcl_axp_router
                req           TYPE REF TO zif_axp_request
                res           TYPE REF TO zif_axp_response
                error_handler TYPE REF TO zif_axp_error_handler
                state         TYPE REF TO ty_state
                parent        TYPE REF TO zif_axp_next OPTIONAL
                base_url      TYPE string OPTIONAL
                path          TYPE string OPTIONAL
                params        TYPE zif_axp_adapter=>ty_fields OPTIONAL.

  PRIVATE SECTION.
    DATA layers TYPE zcl_axp_router=>ty_layers.
    DATA param_handlers TYPE zcl_axp_router=>ty_param_handlers.
    DATA req TYPE REF TO zif_axp_request.
    DATA res TYPE REF TO zif_axp_response.
    DATA error_handler TYPE REF TO zif_axp_error_handler.
    DATA state TYPE REF TO ty_state.
    DATA position TYPE i.
    DATA current_route TYPE i.
    DATA skipped_route TYPE i.
    DATA error TYPE REF TO cx_root.

    " request values of the surrounding router, restored when this one falls through
    DATA parent TYPE REF TO zif_axp_next.
    DATA parent_base_url TYPE string.
    DATA parent_path TYPE string.
    DATA parent_params TYPE zif_axp_adapter=>ty_fields.

    " handlers still to run for the matched route: parameter callbacks, then the route handler
    DATA pending TYPE zif_axp_app=>ty_handlers.
    DATA pending_params TYPE zif_axp_adapter=>ty_fields.

    METHODS applies
      IMPORTING layer         TYPE zcl_axp_router=>ty_layer
      EXPORTING params        TYPE zif_axp_adapter=>ty_fields
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS method_applies
      IMPORTING layer         TYPE zcl_axp_router=>ty_layer
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS invoke
      IMPORTING layer  TYPE zcl_axp_router=>ty_layer
                params TYPE zif_axp_adapter=>ty_fields.

    METHODS run_handler
      IMPORTING handler TYPE REF TO zif_axp_handler
                params  TYPE zif_axp_adapter=>ty_fields.

    METHODS enter_mount
      IMPORTING layer  TYPE zcl_axp_router=>ty_layer
                params TYPE zif_axp_adapter=>ty_fields.

    METHODS merge_params
      IMPORTING params        TYPE zif_axp_adapter=>ty_fields
      RETURNING VALUE(result) TYPE zif_axp_adapter=>ty_fields.

    METHODS leave_to_parent.

    METHODS finish.

    METHODS finish_unmatched.
ENDCLASS.



CLASS zcl_axp_chain IMPLEMENTATION.

  METHOD constructor.
    IF router IS BOUND.
      layers = router->get_layers( ).
      param_handlers = router->get_param_handlers( ).
    ENDIF.
    me->req = req.
    me->res = res.
    me->error_handler = error_handler.
    me->state = state.
    me->parent = parent.

    IF parent IS BOUND.
      parent_base_url = req->get_base_url( ).
      parent_path = req->get_path( ).
      parent_params = req->get_params( ).
      req->set_mount( base_url = base_url path = path ).
      req->set_params( params ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_next~call.
    IF pending IS NOT INITIAL.
      DATA(next_handler) = pending[ 1 ].
      DELETE pending INDEX 1.
      run_handler( handler = next_handler params = pending_params ).
      RETURN.
    ENDIF.

    WHILE position < lines( layers ).
      position = position + 1.
      DATA(layer) = layers[ position ].

      DATA params TYPE zif_axp_adapter=>ty_fields.
      DATA(matched) = applies( EXPORTING layer = layer IMPORTING params = params ).
      IF matched = abap_true.
        invoke( layer = layer params = params ).
        RETURN.
      ENDIF.
    ENDWHILE.
    finish( ).
  ENDMETHOD.


  METHOD zif_axp_next~fail.
    me->error = error.
    state->failed = abap_true.
    CLEAR pending.
    zif_axp_next~call( ).
  ENDMETHOD.


  METHOD zif_axp_next~skip_route.
    skipped_route = current_route.
    CLEAR pending.
    zif_axp_next~call( ).
  ENDMETHOD.


  METHOD applies.
    CLEAR params.

    " error layers run only while an error is pending, all others only without one
    IF xsdbool( layer-kind = zcl_axp_router=>error ) <> xsdbool( error IS BOUND ).
      RETURN.
    ENDIF.
    IF layer-kind = zcl_axp_router=>error.
      result = abap_true.
      RETURN.
    ENDIF.

    IF layer-kind = zcl_axp_router=>route AND layer-route_id = skipped_route.
      RETURN.
    ENDIF.

    DATA(path_matches) = layer-matcher->match( EXPORTING path = req->get_path( ) IMPORTING params = params ).
    IF path_matches = abap_false.
      RETURN.
    ENDIF.

    result = abap_true.
    IF layer-kind = zcl_axp_router=>route.
      result = method_applies( layer ).
    ENDIF.
  ENDMETHOD.


  METHOD method_applies.
    DATA(method) = req->get_method( ).
    result = xsdbool( layer-method = `*`
                      OR layer-method = method
                      OR ( method = `HEAD` AND layer-method = `GET` ) ).
    IF result = abap_true.
      IF layer-method <> `*`.
        state->method_matched = abap_true.
      ENDIF.
    ELSE.
      " remembered for 405 and OPTIONS
      INSERT layer-method INTO TABLE state->allowed.
    ENDIF.
  ENDMETHOD.


  METHOD invoke.
    CASE layer-kind.
      WHEN zcl_axp_router=>error.
        DATA(handled) = error.
        CLEAR error.
        TRY.
            layer-error_handler->handle_error( error = handled
                                               req   = req
                                               res   = res
                                               next  = me ).
          CATCH cx_root INTO DATA(caught).
            zif_axp_next~fail( caught ).
        ENDTRY.

      WHEN zcl_axp_router=>mounted.
        enter_mount( layer = layer params = params ).

      WHEN OTHERS.
        current_route = layer-route_id.
        CLEAR pending.
        pending_params = params.
        IF layer-kind = zcl_axp_router=>route.
          LOOP AT param_handlers INTO DATA(entry).
            DATA(position_of_param) = line_index( params[ name = entry-name ] ).
            IF position_of_param = 0.
              CONTINUE.
            ENDIF.
            " once per request and value
            DATA(call_key) = |{ entry-name }={ params[ position_of_param ]-value }|.
            IF NOT line_exists( state->called_params[ table_line = call_key ] ).
              INSERT call_key INTO TABLE state->called_params.
              INSERT entry-handler INTO TABLE pending.
            ENDIF.
          ENDLOOP.
        ENDIF.
        INSERT layer-handler INTO TABLE pending.
        zif_axp_next~call( ).
    ENDCASE.
  ENDMETHOD.


  METHOD run_handler.
    DATA(current) = handler.
    " the first handler that may do something gets the CSRF check in front of it
    IF state->csrf_pending = abap_true AND handler IS NOT INSTANCE OF zif_axp_passive.
      state->csrf_pending = abap_false.
      INSERT handler INTO pending INDEX 1.
      pending_params = params.
      current = NEW zcl_axp_mw_csrf( ).
    ENDIF.

    DATA(outer_params) = req->get_params( ).
    req->set_params( merge_params( params ) ).
    TRY.
        current->handle( req  = req
                         res  = res
                         next = me ).
      CATCH cx_root INTO DATA(caught).
        zif_axp_next~fail( caught ).
    ENDTRY.
    req->set_params( outer_params ).
  ENDMETHOD.


  METHOD merge_params.
    " parameters of a mount path stay visible inside the mounted router
    result = params.
    LOOP AT req->get_params( ) INTO DATA(outer).
      IF NOT line_exists( result[ name = outer-name ] ).
        INSERT outer INTO TABLE result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD enter_mount.
    DATA segments TYPE string_table.
    DATA(path) = req->get_path( ).
    SPLIT substring( val = path off = 1 ) AT `/` INTO TABLE segments.

    DATA mounted_part TYPE string.
    LOOP AT segments INTO DATA(segment) TO layer-mount_depth.
      mounted_part = |{ mounted_part }/{ segment }|.
    ENDLOOP.
    DATA(rest) = substring( val = path off = strlen( mounted_part ) ).
    IF rest IS INITIAL.
      rest = `/`.
    ENDIF.

    TRY.
        DATA(router) = NEW zcl_axp_router( mounted = abap_true ).
        layer-sub_setup->setup( router ).
        DATA(sub_chain) = NEW zcl_axp_chain( router        = router
                                             req           = req
                                             res           = res
                                             error_handler = error_handler
                                             state         = state
                                             parent        = me
                                             base_url      = req->get_base_url( ) && mounted_part
                                             path          = rest
                                             params        = merge_params( params ) ).
        sub_chain->zif_axp_next~call( ).
        " back in this router
        req->set_mount( base_url = sub_chain->parent_base_url path = sub_chain->parent_path ).
        req->set_params( sub_chain->parent_params ).
      CATCH cx_root INTO DATA(caught).
        zif_axp_next~fail( caught ).
    ENDTRY.
  ENDMETHOD.


  METHOD leave_to_parent.
    DATA(own_base_url) = req->get_base_url( ).
    DATA(own_path) = req->get_path( ).
    DATA(own_params) = req->get_params( ).
    req->set_mount( base_url = parent_base_url path = parent_path ).
    req->set_params( parent_params ).

    IF error IS BOUND.
      parent->fail( error ).
    ELSE.
      parent->call( ).
    ENDIF.

    req->set_mount( base_url = own_base_url path = own_path ).
    req->set_params( own_params ).
  ENDMETHOD.


  METHOD finish.
    IF res->is_finished( ) = abap_true.
      " an error nobody handled, raised after the response was written: it must not look like success
      IF error IS BOUND.
        state->unhandled = abap_true.
      ENDIF.
      RETURN.
    ENDIF.
    IF parent IS BOUND.
      leave_to_parent( ).
    ELSEIF error IS BOUND.
      error_handler->handle_error( error = error
                                   req   = req
                                   res   = res
                                   next  = me ).
    ELSE.
      finish_unmatched( ).
    ENDIF.
  ENDMETHOD.


  METHOD finish_unmatched.
    DATA(method) = req->get_method( ).

    IF state->allowed IS INITIAL OR state->method_matched = abap_true.
      error_handler->handle_error(
        error = zcx_axp_http_error=>not_found( message = |Cannot { method } { req->get_path( ) }| )
        req   = req
        res   = res
        next  = me ).
      RETURN.
    ENDIF.

    " the path exists, but not for this method
    DATA(allowed) = state->allowed.
    IF line_exists( allowed[ table_line = `GET` ] ).
      INSERT `HEAD` INTO TABLE allowed.
    ENDIF.
    INSERT `OPTIONS` INTO TABLE allowed.
    SORT allowed.
    DELETE ADJACENT DUPLICATES FROM allowed.
    res->set( name = `allow` value = concat_lines_of( table = allowed sep = `, ` ) ).

    IF method = `OPTIONS`.
      res->status( 204 )->end( ).
    ELSE.
      error_handler->handle_error(
        error = zcx_axp_http_error=>method_not_allowed( message = |Cannot { method } { req->get_path( ) }| )
        req   = req
        res   = res
        next  = me ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
