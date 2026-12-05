# Example

A filled fallback template for reference.

````markdown
## 📋 Description

Move session storage for `api` from Memcached to Redis, and add a readiness probe that waits for Redis. Existing sessions are not migrated, so users sign in again once after the rollout.

## 📝 Changes

**`charts/api`**
- `values.yaml` — `session.store` (`redis`), `redis.host` (`redis-master.cache.svc`), `redis.tls` (`true`)
- `templates/deployment.yaml` — `readinessProbe` on `/healthz/redis`, `initialDelaySeconds` (`5`)

**`src/session`**
- `store.ts` — `RedisStore` replaces `MemcachedStore`, with a TTL of `86400` seconds
- `store.test.ts` — covers expiry and reconnect

**`docs/runbook.md`** — Redis failover steps

## ✅ Testing

- `npm test` passes, including the new `store.test.ts` cases
- `helm template charts/api` renders, and the `readinessProbe` path matches the route in `src/health.ts`

## ⚠️ Rollout

1. Merge. The next deploy restarts the `api` pods with the Redis store
2. Redis must be `Ready` before the deploy, or the new pods stay `NotReady`
3. All existing Memcached sessions are dropped, and users sign in again once
````
