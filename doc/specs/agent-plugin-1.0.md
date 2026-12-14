# SWE Terminal Agent Plugin 1.0 and Adaptive Protocol Intelligence Management

**Proposed research specification, not a shipped API.** SWE SWARM's goal is to
manage distributed software engineering agents from one terminal viewport.
APIM here means a self-hosted API management service with an adaptive routing
policy. No Azure resource, hosted control plane or vendor account is required
for the gateway itself. Individual providers may require accounts or networking.
Plugin 1.0 is a SWE contract, not an MCP or ACP version.

## Boundaries

Today: `tab → wta-helper → wta-master → ACP CLI`. Session MCP routes actions
back to the owning helper. Keep this path usable with the gateway stopped.

Proposed:

```text
SWE Terminal viewport                         other authorized MCP clients
  tab → helper → master → local ACP CLI                    |
              ↘ gateway client                             |
               self-hosted gateway /mcp ← Streamable HTTP ─┘
                 ├─ registry, policy, routing, quotas, audit
                 └─ isolated adapter workers → distributed runtimes
  management UI → separate admin API → registry and policy revisions
```

The gateway runs independently on an operator-controlled host. It never owns
a shell. A terminal action travels through the existing session MCP approval
path, never directly from a worker to the terminal. A remote session without
an explicitly attached local helper cannot use terminal actions. Provider-owned
tools run elsewhere and must be labeled separately.

## Plugin contract

A signed bundle contains `agent-plugin.json`, immutable adapter code and its
schemas. Example manifest for a deployment with a locally configured route:

```json
{
  "apiVersion": "1.0",
  "id": "org.example.review",
  "version": "1.2.0",
  "displayName": "Review worker",
  "entrypoint": "bin/review",
  "transport": "mcp-streamable-http",
  "endpointRef": "review-cluster",
  "authRef": "review-identity",
  "capabilities": ["tools.list", "tools.call", "progress", "cancel"],
  "permissions": ["network:review-cluster"],
  "limits": { "concurrency": 4, "timeoutMs": 30000 }
}
```

* Require every field above. IDs are lowercase reverse DNS labels, versions
  are SemVer, names are plain text, limits are positive integers capped by
  operator policy. Reject duplicate keys, unknown fields except `x-` extensions,
  incompatible API versions, absolute or escaping entrypoints and untrusted
  signatures. Verify all files against a signed digest before activation.
  Resolve references from local admin configuration, never from model output.
* Transports: `acp-stdio` for a local CLI, `mcp-streamable-http` for MCP,
  `provider-api` for a documented provider-specific bridge. The latter must
  declare the exact subset it can translate. Do not invent a chat interface
  for a tools-only server. No arbitrary command strings or credentials in bundles.
* An isolated worker exchanges UTF-8 newline-delimited JSON-RPC 2.0 with the
  host on stdio. Reserve stdout for protocol frames, stderr for redacted
  diagnostics. Limit frames to 1 MiB; terminate malformed workers. Host calls:

| Method | Parameters → result |
| --- | --- |
| `plugin/initialize` | API version, approved capabilities and limits → version, supported capabilities, schema digest |
| `plugin/health` | empty object → ready/degraded/unavailable, queue depth, reason code |
| `session/open` | opaque binding, workspace grant, optional resume handle → worker session ID and negotiated features |
| `catalog/list` | session ID, kind (`tools`, `resources`, `prompts`), optional cursor → names, descriptions, schemas and optional next cursor |
| `session/invoke` | session ID, operation ID, kind, name, validated arguments, deadline → typed content, completion status and usage |
| `session/cancel` | session ID, operation ID → accepted or already complete |
| `session/close` | session ID → closed; repeated close succeeds |
| `plugin/shutdown` | drain deadline → stopped |

Operations are `tools.call`, `resources.read`, `prompts.get` or `chat.send`;
use the corresponding list grant for discovery. Chat requires an explicit
chat capability. Content is an ordered array of text or typed resource
references subject to access checks. Worker notifications `session/progress`
carry session ID, operation ID, increasing sequence number and bounded text.
Ignore late events after the single terminal result. Validate inputs and outputs
against the negotiated JSON Schemas. Reject unsupported methods with `-32601`,
invalid parameters with `-32602`; return stable application errors for denied,
unavailable, timed out or cancelled operations. Never expose raw exceptions.

Installation stages a disabled revision. Show signer, digest and permission
diff; require admin approval, sandbox launch and health check before enabling.
Effective capabilities are the intersection of declared, negotiated, policy
and user grants. Pin sessions to a revision. Drain before upgrade, retain
the previous verified revision for rollback, and immediately revoke active
grants on disable or uninstall. Stop workers at the drain deadline. Uninstall
removes code and route bindings, not the audit record.

## MCP Streamable HTTP profile

Implement the [2025-06-18 transport](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports)
and corresponding [authorization](https://modelcontextprotocol.io/specification/2025-06-18/basic/authorization)
at one `/mcp` endpoint. This is not the legacy two-endpoint SSE transport.

1. Authenticate each request. POST one JSON-RPC message as `application/json`
   with `Accept: application/json, text/event-stream`. Begin with `initialize`;
   negotiate protocol version and capabilities. Return an opaque, random
   `Mcp-Session-Id` on success. Client sends `notifications/initialized`.
   Require that ID and the negotiated `MCP-Protocol-Version` on subsequent
   requests. A session ID is not authentication.
2. Accept notifications and responses with HTTP 202 and no body. A request
   receives one JSON response or an SSE stream ending after the matching
   JSON-RPC response. Each SSE `data` field contains one JSON-RPC message.
   Forward progress only with an agreed progress token. Preserve upstream and
   downstream ID mappings per session, including cancellation notifications.
3. GET with `Accept: text/event-stream` opens an optional server event stream;
   return 405 if disabled. Never broadcast the same event across connections.
   Use unique event IDs, bounded per-stream replay and `Last-Event-ID` on GET
   reconnect. Revalidate ownership before replay. On a replay gap, signal
   resynchronization and refresh state; never rerun a tool to reconstruct output.
   Disconnect is not cancellation. Use `notifications/cancelled` explicitly.
4. DELETE releases the session and outstanding grants. Unknown or expired IDs
   return 404 and require a fresh handshake. Reject missing required headers
   or unsupported versions with 400, invalid credentials with 401 and an
   authorization challenge, forbidden origins or grants with 403, oversized
   requests with 413 and quota exhaustion with 429 plus `Retry-After`.
   Keep tool execution errors (`isError`) distinct from JSON-RPC errors.

Expose only negotiated `tools/list`, `tools/call`, `resources/list`,
`resources/read`, `prompts/list` and `prompts/get`. Namespace tool names by
plugin ID, reject collisions and scope cursors to a catalog revision. Recheck
permissions on every call, not just discovery. Advertise list changes only
when supported. Sampling, elicitation and filesystem roots default off.

## Routing and operations

Bind principal, tenant, workspace, window, tab, helper generation, plugin
revision and remote session in a server-side record. Only the local owner
can attach or transfer a binding. Stashing a pane preserves it; closing a tab
revokes it. Cancel outstanding work and discard stale responses on transfer.
Never trust a worker-supplied tab ID. Require local confirmation according to
the terminal's existing policy; an admin grant cannot bypass it.

Filter routes by authorization, capability, residency, model and health first.
Prefer an explicit user pin, then the least queued eligible endpoint, breaking
ties by stable ID. Explain exclusions in the UI. Apply per-tenant and per-worker
rate, concurrency, byte and time budgets; bound queues and evict slow streams.
Open a circuit after repeated failures, probe before reopening. Retry only
idempotent reads within deadline. For uncertain mutations show **outcome
unknown** and require reconciliation. Never silently move conversation context
to another provider.

Bind loopback by default. Remote access requires TLS, allowlisted origins,
audience-bound OAuth tokens and separate admin scopes. Validate issuer, expiry,
resource and scopes. Use separate downstream credentials; never forward inbound
tokens. Restrict worker filesystem and network access to grants. Treat remote
content as untrusted data, not terminal escape sequences or executable UI.
Store configuration revisions and encrypted bindings locally. Keep short-lived
replay data separate from audit records. Audit decision, correlation ID, route,
latency, usage and status, not prompts, outputs, keys or ******
After restart invalidate unrecoverable sessions rather than guessing ownership.

## Single-viewport management UI

| Surface | Operator interaction |
| --- | --- |
| Runtime explorer | Register an endpoint, select adapter and identity, verify negotiated capabilities and health, attach a workspace. |
| Plugin manager | Inspect signature, schemas and permissions; stage, approve, update, drain, roll back or remove a revision. |
| Terminal and conversation | Keep shell and agent side by side; show active destination, stream progress, review action arguments, approve once, deny, cancel or detach. |
| Route and policy editor | Set grants, pins, quotas, retention and failover; preview eligible routes and diff changes before applying a revision. |
| Operations inspector | Inspect redacted traces, stream continuity, latency, failures and budgets; reconnect, reconcile uncertain work or export sanitized records. |

Use a separate authenticated `/admin/v1` API for runtime, plugin and policy
resources (list, read, create, update with `If-Match`, delete) and read-only
session and audit views. Reject stale edits with 412. Viewers inspect, operators
manage assigned sessions, administrators change configuration. Hide unavailable
actions with an accessible explanation; enforce permissions server-side.
All views support keyboard navigation, focus restoration, screen-reader labels,
high contrast and localized status text. A disconnected gateway must not block
local shell input.

## Interoperability and release gates

Evaluate OpenClaw, Copilot Studio, Cowork, Aether, Claude Cowork, Grokbot,
ChatGPT and Darbot independently. For each, record vendor API/version,
client versus server role, authentication, supported operations, streaming,
cancellation and data retention. Use direct MCP only when the peer supports
the complementary role. Otherwise require a documented adapter and permission
to use it, or mark the runtime unavailable. These are candidates, not claims
of compatibility.

Before declaring 1.0, demonstrate offline local operation, a real ACP CLI and
a remote MCP peer in two tabs; JSON and SSE results; cancellation and reconnect
without duplicate mutations; rejected cross-tenant replay and expired grants;
bounded overload and worker crash recovery; upgrade and rollback; and a
keyboard-only install-to-revoke flow. Verify no terminal input occurs after
denial or closure and no sensitive payload appears in exported diagnostics.
