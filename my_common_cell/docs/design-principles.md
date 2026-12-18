# Designing reusable cells

## Put the public operation first

A caller should be able to find a component without knowing how it was built.
Use the first directory for the form a caller needs, then group by function.

- `logics` holds types, constants and functions. A function that calls several
  other functions still lives here. For example, `ByteLanes::locate` computes
  the transfer geometry and calls `ByteWord::mask`.
- `interfaces` holds signals and modport directions. An interface owns no
  handshake state. Its two endpoints agree on the sampling edge.
- `modules` holds instantiable hardware, including combinational modules.
  Place a provider contract next to the modules that use it. Document which
  edge accepts an input, what remains live and which event releases it.

Use these names in the source tree. Keep the native Veryl package namespace
stable when a function acquires more internal steps. Keep constraints and
passive checks with the component whose structure they describe.

## Compose around the owner of state

First identify who already owns the bytes, identities and decisions.
A transaction table can use `ByteLanes` and `ByteWindow` to place an incoming
beat into its selected row. Interleaved IDs can then progress independently.
Adding a shared packet accumulator there would mix the streams or force
serialization. An ordered stream has a different owner. `ByteRealigner`
retains the unfinished output word and its packet boundary. A dense width
converter fixes the two lane offsets to zero and reuses the same accumulator.

A composition earns its own module when it supplies a useful contract. For
example, `RamToStream` reserves space for a synchronous read before issuing it,
retains a stalled response and presents a dense stream. `StreamToRam` uses
the packet boundary to retire a write and expands enables into a per-bit mask.
The [RAM copy example](../examples/src/ram_copy.veryl) joins their address
handshakes. Decisions about overlap, scheduling and recovery belong to the
integrating design.

Keep the [slot protocol](selection.md#reserving-and-retiring-rows) independent
of each lookup policy. The ordinary FIFO has no key pins. The keyed pool
uses two sidebands to select queues independently. Both ports share the
handshake through a mixin. Bind the concrete port at each endpoint and
keep the row contents in client storage.
Reuse the cursors directly if existing row state already encodes capacity.

## Constrain what a cell interprets

A queue, slice or mailbox can transport an opaque packed type. A decoder
that depends on named fields fixes their layout and exposes only the
parameters that vary. A keyed lookup uses the same type on both sides.
Reserve module prototypes for interchangeable implementations such as the
slot ordering policies and memory providers.

Use the same generic arguments at both ends of a modport. Check the
generated SystemVerilog connection as well as the Veryl source. Check
instance parameters at the owning module when they determine capacity or
addressing. For example, the two asynchronous queue stores share one
depth check at their pointer controller. RAM ports carry their own
dimensions, so both the storage and the stream adapter check their view
of the port at time zero.

## Make storage and timing choices explicit

- A register cut moves the timing boundary. Specify its forward latency,
  backward path, capacity, reset behavior and whether it can sustain
  simultaneous dequeue and enqueue. A cut can hold a fragment of the next
  packet. It gives no guarantee of whole-packet buffering.
- Separate a controller from storage when both implementations can honor
  the access pattern. The register and dual-clock RAM versions of the
  asynchronous queue share pointer control. A RAM user supplies a provider
  that meets its port, latency and collision contract.
- When storage changes how an operation works, expose the operation as the
  contract. The sparse and RAM-backed slot orders implement the same ordering
  contract with different search and update logic.
- A realigner shifts, merges and drains overlapping byte ranges on one edge.
  A single addressed RAM read and write cannot implement that register update
  directly. Add a separate buffer when a caller needs more queue depth.

Keep a test for each observable boundary. Include simultaneous transfers,
stalls, reset with live state, partial tails and all supported storage
variants. Compare timing under equal widths, endpoint loads and constraints.
Keep examples buildable as ordinary consumers of the public API.
