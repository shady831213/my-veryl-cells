# Connecting a register target

Instantiate [AxiLiteRegisterFrontend](../src/bus/register/axi_lite.veryl)
and a [RegisterPort](../src/bus/register/port.veryl) on the same clock.
Connect the frontend to the master modport and the register owner to the
slave modport. For an AXI address width other than the default 32, instantiate
the port with `REQUEST: RegisterBus::<B::ADDRESS_WIDTH>::Request`.

The owner decodes the byte address, applies byte enables and register side
effects exactly once at request acceptance, and returns data and status.
When request_ready is low, the master retains request_valid and the whole
request. The register owner can wait for response capacity before accepting.
On the return lane, the owner retains response_valid, status and data until
the frontend accepts them. A stalled return must not repeat a register write. Another frontend can use
the same target by implementing this request/response interface.

The frontend's API documentation illustrates W arriving before AW and B
under backpressure. The [native bus test](../tests/src/bus/axi_lite.veryl)
exercises the frontend against a register target.
