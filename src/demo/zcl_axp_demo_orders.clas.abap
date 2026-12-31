"! Create, read, update and delete on the table entity ZR_AXPDemoOrder; mount it as a router.
"! Handlers are methods, registered with zcl_axp=>method( ).
CLASS zcl_axp_demo_orders DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.

    "! What the client sees: order_id is orderId in JSON
    TYPES:
      BEGIN OF ty_order,
        order_id TYPE zr_axpdemoorder-orderId,
        customer TYPE zr_axpdemoorder-customer,
        quantity TYPE zr_axpdemoorder-quantity,
        note     TYPE zr_axpdemoorder-note,
      END OF ty_order.

    METHODS list
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response.
    METHODS create_order
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    METHODS read
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    "! PUT: the body is the whole order
    METHODS replace
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    "! PATCH: only the fields in the body change
    METHODS change
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    METHODS remove
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The order the path names; 404 if there is none
    METHODS selected
      IMPORTING req           TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE ty_order
      RAISING   zcx_axp_http_error.
    METHODS check
      IMPORTING order TYPE ty_order
      RAISING   zcx_axp_http_error.
    "! Writes a changed order, keeping the number the path names
    METHODS save
      IMPORTING order TYPE ty_order
                id    TYPE ty_order-order_id
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_axp_demo_orders IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    app->use( zcl_axp_mw=>json_body( ) ).
    app->route( `/`
      )->get( handler = zcl_axp=>method( obj = me meth = `list` )
              meta    = VALUE #( summary = `List orders` tags = VALUE #( ( `orders` ) ) )
      )->post( handler = zcl_axp=>method( obj = me meth = `create_order` )
               meta    = VALUE #( summary = `Create an order` tags = VALUE #( ( `orders` ) ) ) ).
    app->route( `/:id`
      )->get( handler = zcl_axp=>method( obj = me meth = `read` )
              meta    = VALUE #( summary = `Read an order` tags = VALUE #( ( `orders` ) ) )
      )->put( handler = zcl_axp=>method( obj = me meth = `replace` )
      )->patch( handler = zcl_axp=>method( obj = me meth = `change` )
      )->delete( handler = zcl_axp=>method( obj = me meth = `remove` ) ).
  ENDMETHOD.


  METHOD list.
    DATA orders TYPE STANDARD TABLE OF ty_order WITH EMPTY KEY.
    SELECT orderId, customer, quantity, note
      FROM zr_axpdemoorder
      ORDER BY orderId
      INTO TABLE @orders
      UP TO 100 ROWS.
    res->json( orders ).
  ENDMETHOD.


  METHOD create_order.
    DATA order TYPE ty_order.
    req->body_json( CHANGING data = order ).
    check( order ).

    DATA(row) = CORRESPONDING zr_axpdemoorder( order MAPPING orderId = order_id ).
    INSERT zr_axpdemoorder FROM @row.
    IF sy-subrc <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>conflict( message = |Order { order-order_id } already exists| ).
    ENDIF.
    " relative, so it resolves against the service the client called
    res->status( 201 )->set( name = `location` value = |orders/{ order-order_id }| ).
    res->json( order ).
  ENDMETHOD.


  METHOD read.
    res->json( selected( req ) ).
  ENDMETHOD.


  METHOD replace.
    DATA(id) = selected( req )-order_id.
    DATA order TYPE ty_order.
    order-order_id = id.
    req->body_json( CHANGING data = order ).
    save( order = order id = id ).
    res->json( order ).
  ENDMETHOD.


  METHOD change.
    " reading the body into the stored order leaves the fields it does not name
    DATA(order) = selected( req ).
    DATA(id) = order-order_id.
    req->body_json( CHANGING data = order ).
    save( order = order id = id ).
    res->json( order ).
  ENDMETHOD.


  METHOD remove.
    DATA(id) = selected( req )-order_id.
    DELETE FROM zr_axpdemoorder WHERE orderId = @id.
    res->status( 204 )->end( ).
  ENDMETHOD.


  METHOD selected.
    DATA(id) = req->param( `id` ).
    " a longer value would be cut off and could name another order
    IF strlen( id ) <= 10.
      DATA(key) = CONV ty_order-order_id( id ).
      SELECT SINGLE orderId, customer, quantity, note
        FROM zr_axpdemoorder
        WHERE orderId = @key
        INTO @result.
      IF sy-subrc = 0.
        RETURN.
      ENDIF.
    ENDIF.
    RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |Order { id } not found| ).
  ENDMETHOD.


  METHOD check.
    " the number goes into URLs
    IF NOT matches( val = order-order_id pcre = `[A-Za-z0-9_-]+` ).
      RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `orderId needs letters, digits, - or _`
                                                         target  = `orderId` ).
    ENDIF.
    IF order-customer IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `customer is required` target = `customer` ).
    ENDIF.
    IF order-quantity <= 0.
      RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `quantity must be positive` target = `quantity` ).
    ENDIF.
  ENDMETHOD.


  METHOD save.
    IF order-order_id <> id.
      RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `orderId cannot change` target = `orderId` ).
    ENDIF.
    check( order ).
    DATA(row) = CORRESPONDING zr_axpdemoorder( order MAPPING orderId = order_id ).
    UPDATE zr_axpdemoorder FROM @row.
  ENDMETHOD.

ENDCLASS.
