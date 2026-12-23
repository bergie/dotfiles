# NoFlo Component Basics (NoFlo 2.x)

Components are the elementary building blocks of NoFlo programs. A graph places each component in a node, and connects nodes to each other with edges. When a graph becomes a running program (a network), the runtime instantiates the component of each graph node. The runtime connects their ports with the edges in the graph.

This reference describes NoFlo 2.x. Everything is plain ESM with no build step, on Node.js >= 22. New code has no 1.x compatibility path. Do not write CommonJS components.

## Package layout and discovery

NoFlo 2.x core does not discover anything. Applications supply a component registry. On Node.js the registry comes from `@noflo/loader-node` (`createNodeModulesRegistry(baseDir)`), which discovers components through fbp-manifest. Library authors do not instantiate the registry, but the library layout must match what the loader scans:

- Put component files in `components/`. Put graph files in `graphs/` (`.fbp`, `.json`). The runtime registers graph files as pre-parsed subgraph components. Put fbp-spec suites in `spec/`. The runtime associates suites to components by file basename.
- Components are `.js` files (ESM through the package's `"type": "module"`). The loader does not discover `.mjs` files. The loader imports all components at discovery. Component modules must have no side effects at import time: no server starts, no file writes, no timers.
- The generated `fbp.json` manifest cache is an application concern. Never commit it to a library.

## Component metadata

A component's name is its file basename, namespaced by the package's library identifier: the npm package name minus any `@scope/` prefix and minus a leading `noflo-`. So `components/Bar.js` in package `foo` is `foo/Bar`. In `@acme/widgets` the name is `widgets/Bar`. `@noflo/noflo` itself uses bare names like `Repeat`. Use verbs for component names, not nouns: `DoSomething`, not `SomethingDoer`.

In addition to name, components can have an `icon` and a textual `description`. Icons match a Font Awesome icon name (without any `fa-` or `fas-` prefix). The library-level default comes from the `noflo.icon` key in `package.json`. Keep that key.

## Port declarations

Components define their interface with `inPorts` and `outPorts`. Every port must declare a specific data type (for example `string`, `boolean`, `object`, `int`, or `all`) to enforce boundaries. The `required` flag tells which ports must at least be connected for the component to work.

- Firing inports trigger the component to execute when they receive data.
- Control ports (`control: true`) are used for passing configuration values and are non-firing. Components usually receive configuration values once at startup as IIPs, not as part of the data stream. A read from a control port does not "consume" the packet. The port buffers the latest stream and keeps the brackets. A newer incoming stream discards the older buffered one. `getStream()` reads a grouped configuration stream. A control port with the `required` flag does not make the component wait for that port at runtime. Send IIPs and data in the correct order, or handle absence. Give a control port a `default` where a useful default exists. The delivery order of IIPs and data within one activation is not guaranteed. Guard reads with `hasData` and keep a local fallback.
- Addressable ports (ArrayPorts, `addressable: true`) accept multiple distinct connections. When processing data, the component reads from or sends to specific connection indexes. Typical use case: a routing component that decides the sub-flow for each packet.

## Information packets (IPs) and streams

Components may interact with the rest of the program only through packets. An Information Packet (IP) is not just raw data. It contains a type:

- `data`: standard data payloads.
- `openBracket` and `closeBracket`: used to group a sequence of related IPs together.

In NoFlo, a "stream" refers specifically to a sequence of packets bounded by these brackets. The `hasData` and `hasStream` methods express more complex firing patterns, for example activation only when a suitable set of packets is available across several inports. The methods check whether ports contain the needed data.

## Component lifecycle and process API

When a component is instantiated, it is inert and does nothing. Components fire (their `process` function runs) when they receive packets on firing inports. If a component reads packets (`getData` or `getStream`) from the firing inports, the component activates.

The process contract is: check preconditions with `has`/`hasData`. Then activate. Get the values with `get`/`getData`. Do not read from a port while the activation still waits for more data. That read is an activation error: the activation never runs again (load never drains, `shutdown()` hangs). Check everything with `has` first. Get the values and process to completion only after the firing pattern is confirmed. Note that on control ports `has()` reports whether a data IP is present in the buffered stream. Buffered brackets alone do not satisfy it.

The has-first rule covers every port that the activation will consume, not only the firing ports. A collector that waits for complete streams on several ports must has-check every one of them. Include per-connection `hasStream(["data", idx])` completeness before the collector consumes the message. An activation that consumes one port and early-returns without `done()` stays open. A synchronous handler that activated and returned does not auto-deactivate. Data that arrives late cannot re-fire while `load` is above zero. The network hangs at shutdown, and the waiting activation loses the message.

The `process` function receives an `input` and an `output` object. They represent the execution context:

- The `input` object is used to check for and retrieve incoming packets.
- The `output` object provides an isolated context to send packets downstream with automatic bracket forwarding.

When a component is activated, it may `send` data packets to its outports. After the component completes the operations that the packets triggered, it deactivates with a call to `done()` on the output context. To send one packet and finish, use the `sendDone` shortcut.

A typical way to start a NoFlo network is to send Initial Information Packets (IIPs) to various components. The IIPs start the data flow. IIPs are also often used for configuration. The network is considered finished and will terminate when all components have deactivated and there are no in-flight packets.

Components declare their forwarding rules in the constructor (for example `forwardBrackets: { in: ['out', 'error'] }`, the default). This enables automatic bracket forwarding. In most cases, forward brackets through the main inports and outports.

The process function fires on data IPs only. Brackets never trigger it. Do not forward groupings by hand. `forwardBrackets` does this. With multiple data outports, declare `forwardBrackets` in the constructor. List every port that must carry the grouping. Set it to `{}` for components where grouping has no meaning (generators, sinks). Note this rule: forwarded brackets attach to actual sends, not to ports. An outport listed in `forwardBrackets` that receives no send during an activation stays silent. On an error path, only the `error` port gets the grouping. Data outports receive nothing, not even empty groups.

### Component example

```javascript
import { Component } from "@noflo/noflo";

export function getComponent() {
  const c = new Component({
    description: "A standard component example",
    inPorts: {
      in: { datatype: "string" },
    },
    outPorts: {
      out: { datatype: "string" },
      error: { datatype: "object" },
    },
  });

  c.process((input, output) => {
    if (!input.hasData("in")) return;
    const data = input.getData("in");

    // Process and send
    output.sendDone({ out: data.toUpperCase() });
  });

  return c;
}
```

Components with multiple inports can check presence of data on them with a single call:

```javascript
if (!input.hasData("porta", "portb")) { return; }
```

The canonical library export is the named `getComponent` function returning a component instance.

### Async and await rules

NoFlo interprets a Promise that the `process` function returns as an implicit `output.sendDone(resolvedValue)` (a rejection becomes `done(err)`). Therefore:

- Never declare the top-level `process()`, `relay()`, or `processMessage()` functions as `async`.
- Pick one style per component. Do not mix the styles, because a mix of styles corrupts the activation lifecycle:
  - Promise-pure: do the async work. Return the Promise with the output map as the resolved value. Never call `send`/`done` inside. The `output` parameter can then be omitted from the callback signature.
  - Explicit: call `output.send`/`output.sendDone`/`output.done` yourself and return nothing.
- If you need an inner async helper, call it and do not await its result. Attach `.catch((err) => output.done(err))` and do not return its Promise to the top-level API.

### Backpressure

Edges in 2.x apply backpressure from the consumer side, with high-water marks. `output.send` and `output.sendDone` return Promises that resolve when the receiving edges admitted the packet(s). Sending a single packet per activation without awaiting admission is safe. Fan-out loops (one input that splits into many outputs) must await admission inside an inner async function:

```javascript
c.process((input, output) => {
  if (!input.hasData("in")) return;
  const data = input.getData("in");
  const sendAll = async () => {
    for (const part of data.split("\n")) {
      await output.send({ out: part }); // respects the edge high-water mark
    }
    output.done();
  };
  sendAll().catch((err) => output.done(err));
});
```

Do not return the inner Promise from `process`. To pace output inside generator bodies that run long, await `output.send` (without `done`).

### Addressable ports

Regular NoFlo ports can connect to multiple edges. For inports, the port treats packets from any of these edges the same way. Outports also send the packet through all of the connected edges.

ArrayPorts are read from and written to only a specific edge at a time. An index identifies the edge that connects to the port. For example, the IIP `'foo' -> IN[3] Bar` goes to index `3` of the `in` port of node `Bar`.

With addressable inports, you check for packet availability with `hasData(['portname', index])` and read a packet with `getData(['portname', index])`. Note that `getData` consumes the packet from the port. The port method `attached()` provides a list of indexes that are connected:

```javascript
const indexesWithData = input
  .attached("in")
  .filter((idx) => input.hasData(["in", idx]));
```

Send a packet to a particular index by setting the `index` in packet options:

```javascript
import { IP } from "@noflo/noflo";

output.sendDone({
  out: new IP("data", msg, { index: 1 }),
});
```

### Scoped packets

NoFlo supports data-flow isolation with packet scopes. A component that receives packets with a scope does not see packets from another scope in the same run. Each scope acts as a parallel virtual instance of the network. A typical use case: isolate the data flow for each HTTP request that arrives:

```javascript
import { IP } from "@noflo/noflo";

server.on("request", (req, res) => {
  output.send({
    // Create isolated flow for each HTTP request
    out: new IP("data", { req, res }, { scope: uuid() }),
  });
});
```

Packets that the component sends during a scoped execution inherit the scope. Downstream components usually do nothing about the scope. The scope propagates automatically with a scoped packet.

Components that mix unscoped data with scoped data can set `scoped: false` on the inports that must ignore scopes. Setting `scoped: false` on an outport strips scope from sent packets.

### Generator components

Most components act on a single input, produce an output, and deactivate. Some components need to output multiple packets over time: polling services, stream readers, network servers, event listeners. These are generator components. Generator rules:

- Store the resources that the generator holds (sockets, intervals, contexts) on the instance or in the `getComponent` closure. Map resources by scope when the generator is per-scope (one server per scoped flow).
- Keep the activation context open (do not call `done`) for as long as the resource lives. Deactivate it when the resource is released.
- Register a `tearDown` (it may be async) that releases every resource that the generator holds. It runs at network shutdown. A network that cannot shut down is a component bug. For `node:http` servers, close keep-alive connections (`closeAllConnections()`) or the close callback never fires.
- Emit from event handlers with `component.outPorts.<port>.sendIP(new IP("data", data, { scope }))` rather than through a stale `output` handle from a past activation.
- Pace ongoing output with `await output.send(...)` to respect edge backpressure.

## Boundaries and state

**Activation**: Components may not act on their own. They only trigger on packets received in their firing inports, and may only do operations once they have activated.

**Statelessness**: Design components to be as stateless as possible. Do not store intermediate state in component instance variables, because instance state causes race conditions in asynchronous graphs. Rely only on the packets that arrive and on bracket boundaries to provide the context. The only exception is generator resources (see Generator Components).

**Empty is valid**: never falsy-guard inputs (`if (!data) return;`). That check leaves the activation open and treats the empty string as missing data. The empty string is valid data. Send what you received.

**Side effects**: Components can also have side effects: network requests, file writes, and similar operations. Mark these side effects in the component description.

**Errors**: Declare an `error` outport (`datatype: "object"`) on every component that can fail. Without one, the network throws an error instead of routing it. Routing conventions: use `output.error(err)` and then `output.done()` when nothing was sent yet. Use `output.done(err)` after a partial send. `output.sendDone(err)` also routes an Error (or Error array) to the error port. Wrap operations that can fail (`JSON.parse`, `new RegExp`) and route the error. Do not let exceptions escape the process function except through the error port convention. NoFlo Assembly components work with a message object where errors are added to an array instead.

## NoFlo Assembly (@noflo/assembly)

Use NoFlo Assembly for typical processing pipelines. It keeps error handling and graph structure simple. Assembly components usually have only an `in` and an `out` port, apart from configuration control ports.

Assembly lives in the `@noflo/assembly` package (in-tree at `packages/assembly` in the noflo monorepo). It declares `@noflo/noflo` as a peer dependency, ESM only. NoFlo Assembly components must import from `@noflo/assembly` instead of `@noflo/noflo`:

```javascript
import { Component } from "@noflo/assembly";

class MyComponent extends Component {
  // ...
}

// Required export pattern for NoFlo to load the component
export function getComponent() {
  return new MyComponent();
}
```

Use named classes (not anonymous functions) for better stack traces when errors occur.

### Assembly message structure

Assembly components work with a standardized message object:

```javascript
{
  errors: Error[],  // Required array for accumulating processing errors
  // ... other arbitrary data fields
}
```

All components in the pipeline can add errors to the `msg.errors` array, and downstream components check `failed(msg)` before they process the message.

### Relay components (`in` → `out`)

Components with only `in` and `out` ports use the `relay()` method pattern:

```javascript
import { Component } from "@noflo/assembly";

class BuildFrame extends Component {
  constructor() {
    super({
      description: 'Builds car frame',
      validates: { id: 'num' },
      // Port definition is not necessary
    });
  }

  relay(msg, output) {
    msg.chassis = {
      id: msg.id,
      frame: 'Steel Frame',
    };
    output.sendDone(msg);
  }
}

export function getComponent() {
  return new BuildFrame();
}
```

For relay components:

- Port definition is optional. The constructor auto-creates the `in` and `out` ports
- The runtime applies validation automatically before it calls `relay()`
- If validation fails, the message moves on with its errors, and the runtime does not call `relay()`

### Multi-route components

Components with multiple input or output ports implement a `processMessage()` method instead:

```javascript
import { Component } from "@noflo/assembly";

class MountEngine extends Component {
  constructor() {
    super({
      description: 'Mounts 3rd party engine on chassis',
      inPorts: {
        in: {
          datatype: 'object',
          description: 'Assembly',
        },
        engine: {
          datatype: 'string',
          description: 'Engine name',
          control: true, // for simplicity of example graph
        },
      },
      validates: { chassis: 'obj' },
    });
  }

  processMessage(input, output) {
    if (!input.hasData('in', 'engine')) { return; }

    const msg = input.getData('in');
    const engine = input.getData('engine');

    // Message validation is explicit for multi-route components
    if (!this.validate(msg)) {
      output.sendDone(msg);
      return;
    }

    msg.chassis.engine = engine;
    output.sendDone(msg);
  }
}

export function getComponent() {
  return new MountEngine();
}
```

The Component constructor automatically wires `processMessage()` to the process function of the component. (The 1.x name for this hook was `handle`. The name changed because `handle` collided with the 2.x `Component.handle` property, where the engine stores the process function.)

### Validation rules

The `validates` property in the constructor defines validation rules for message fields. You can specify the rules in two forms:

Array syntax (checks presence with the `'ok'` validator):

```javascript
validates: ['id', 'user.name', 'body.id']
```

Object syntax (specific validators):

```javascript
validates: {
  id: 'num',
  'user.name': 'str',
  'user.age': '>0',
  body: 'obj',
  text: 'ok',
}
```

Built-in validators:

| Validator | Description |
|-----------|-------------|
| `'ok'` | Value is truthy |
| `'def'` | Value is defined (not undefined) |
| `'set'` | Value is set (not undefined or null) |
| `'num'` | Value is a number |
| `'str'` | Value is a string |
| `'obj'` | Value is an object (non-null) |
| `'func'` | Value is a function |
| `'>0'` | Value is a positive number |

The `validate(msg, rules)` method works like this:

1. Checks if the message already contains errors (returns `false` if so)
2. Applies validators to the specified fields (dotted paths dig into nested objects)
3. Adds errors to the `msg.errors` array if validation fails
4. Returns `false` if validation fails, `true` otherwise

For relay components, validation is automatic. For multi-route components, call it explicitly:

```javascript
if (!this.validate(msg)) {
  output.sendDone(msg);
  return;
}
// Normal processing
```

Pass custom rules as the second argument:

```javascript
if (!this.validate(msg, { id: 'num', 'site.url': 'ok' })) {
  output.sendDone(msg);
  return;
}
// Normal processing
```

### Error handling

NoFlo Assembly uses one error handling pattern. Errors accumulate in the message object:

```javascript
import { fail, failed } from "@noflo/assembly";

// Add errors to message
fail(msg, new Error('Something went wrong'));

// Add multiple errors
fail(msg, [err1, err2, err3]);

// Check if message has errors
if (failed(msg)) {
  // Forward failed message without processing
  output.sendDone(msg);
  return;
}
```

When an error occurs, add it to the message and send it to all outputs for that message type:

```javascript
if (err) {
  output.sendDone(fail(msg, err));
  return;
}

// Multiple outputs - send failed message to all
fail(msg, err);
output.sendDone({
  main: msg,
  aux: msg,
});
return;
```

### Output to multiple outports

Use `output.sendDone()` with an object that maps port names to messages:

```javascript
output.sendDone({
  main: msg,
  aux: msg,
});
```

All specified ports receive their respective messages, and the component deactivates.

### Concurrency helpers

For parallel processing pipelines, use `fork()` and `merge()` to handle message isolation:

```javascript
import { fork, merge } from "@noflo/assembly";

// Fork message for parallel branches
const m1 = fork(msg);
const m2 = fork(msg);

// Send to parallel branches
output.sendDone({
  branch1: m1,
  branch2: m2,
});
```

Fork options:

```javascript
// Exclude certain properties from being copied
const m1 = fork(msg, ['excludeMe']);

// Clone certain properties (deep copy) instead of reference
const m2 = fork(msg, [], ['cloneMe']);
```

Merge forks back together:

```javascript
const b = input.getData('b');
const c = input.getData('c');

// Merge - first parameter takes priority
const car = merge(c, b);
output.sendDone(car);
```

The merge function combines messages. Properties of the first message take priority over the second.

See the `@noflo/assembly` package itself (`packages/assembly` in the noflo monorepo) for documentation and the car-assembly example project.

## Coding standards

NoFlo 2.x is ES Modules only: packages use `"type": "module"`, `import`/`export` syntax, and explicit `.js` extensions in relative imports. There is no build step. No Babel, Webpack, or CoffeeScript. Target Node.js >= 22.

- Use JSDoc annotations for TypeScript type definitions (`npm run types` runs `tsc --checkJs` in the monorepo packages).
- Format with Biome. Monorepo packages declare no separate linter.
- Test components with fbp-spec suites in `spec/`, which `@noflo/fbp-spec-runner` runs, plus `node:test` for the cases the runner cannot express. Test pitfalls:
  - fbp-spec `inputs` post in map order. Data on a firing port triggers the component with no delay. List control ports before the firing port, or the component fires with configuration missing.
  - The runner asserts data IPs only. Fan-out expectations evaluate against the last packet that the port received. Intermediate fan-out packets, error-port values, scopes, and bracket structure belong in `node:test`.
  - An error that goes to an error port that is not in `expect` vanishes. The case then times out instead of failing fast. Always assert the error port on failure paths (`path: $.message` + `contains`).
  - When you drive sockets directly in `node:test`, attach all waiters and collectors before you send any IPs. An activation's packets arrive as one synchronous burst and can complete inside the post that triggers them. Clean up generators in a `finally` with `await c.shutdown()`. If a server leaks, it keeps the process alive.
- Resolve dependencies in this order: web platform standards first (`fetch`, `URL`, `crypto.randomUUID`, `structuredClone`, WebCrypto digests). Then `node:` built-ins for the parts the standards do not cover. Third-party packages last. Prefer native methods over lodash or underscore, `fetch` over request libraries, and the Promise APIs (`node:fs/promises`) over callback style.
- Component modules must be side-effect free at import time.

The full normative authoring rules and the complete pitfall quick reference live in the noflo monorepo at `documents/component-library-migration.md`. `documents/component-loading.md` documents how the runtime loads components.
