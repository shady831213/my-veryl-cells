# Connecting a register target

Instantiate [AxiLiteRegisterFrontend](../src/modules/bus/register/axi_lite.veryl)
and a [RegisterPort](../src/interfaces/bus/register_port.veryl) on the same clock.
Connect the frontend to the master modport and the register owner to the
slave modport. Bind both sides to the exact address-width expression used
by the frontend. For example, the following instance uses AXI4-Lite package `B`.

```veryl
inst target: my_common_cell::RegisterPort::<B::ADDRESS_WIDTH>;
inst frontend: my_common_cell::AxiLiteRegisterFrontend::<B> (
    clk, rst_n, axi, core: target,
);
```

The port derives its request from `RegisterBus::<B::ADDRESS_WIDTH>::Request`.
Reusing the same specialization keeps the generated SystemVerilog interface
identical even when two different expressions evaluate to the same width.
The response has a fixed 64-bit data field and a two-bit status.

The owner decodes the byte address, applies byte enables and register side
effects exactly once at request acceptance, and returns data and status.
When request_ready is low, the master retains request_valid and the whole
request. The register owner can wait for response capacity before accepting.
On the return lane, the owner retains response_valid, status and data until
the frontend accepts them. A stalled return must not repeat a register write. Another frontend can use
the same target by implementing this request/response interface.

The frontend's API documentation illustrates W arriving before AW and B
under backpressure. The [native bus test](../tests/src/modules/bus/register/axi_lite.veryl)
exercises the frontend against a register target.
