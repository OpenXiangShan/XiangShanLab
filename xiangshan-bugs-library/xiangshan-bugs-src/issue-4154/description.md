# Background

## Problem

How to design a more efficient entry rule for a new load/store request when a load/store with the same address already exists in the `ubuffer`？

* **Old Design**: Always **reject** the new request.
* **New Desig**n: Consider **merging** requests.

## Merge Scenarios

‼️If the new one can be merge into the existing one, both need to be  `NC`.

1. **New Store Request:**
   1. **Existing Store:** Merge (the new store is younger).
   2. **Existing Load:** Reject.

2. **New Load Request:**
   1. **Existing Load:** Merge (the new load may be younger or older. Both are ok to merge).
   2. **Existing Store:** Reject.

# What this PR do? 

## 1. Entry Actions

1. **Allocate** a new entry and mark as `valid`
   1. When there is no matching address.
2. **Allocate** a new entry and mark as `valid` and `waitSame`:
   1. When there is a matching address, and:
      * The virtual addresses and attributes are the same.
      * The older entry is either selected to issue or issued.
3. **Merge** into an Existing Entry:
   1. When there is a matching address, and:
      * The virtual addresses and attributes are the same.
      * The older entry is **not** selected to issue or issued.
4. **Reject** the New Request:
   1. When the ubuffer is full.
   2. When there is a matching address, but:
      * The virtual addresses or attributes are **different**.

**NOTE:** According to the definition in the TL-UL SPEC, the `mask` must be continuous and naturally aligned, and the `addr` must correspond to the mask. Therefore, the "**same attributes**" here introduces a new condition: the merged `mask` must meet the requirements of being continuous and naturally aligned (function `continueAndAlign`). During merging, the block offset of addr must be synchronously updated in `UncacheEntry.update`.

## 2. Handshake Mechanism Between `LoadQueueUncache (M)` and `Uncache (S)`

> `mid`: master id
>
> `sid`: slave id

**Old Design:**

- `M` sends a `req` with a **`mid`**.
- `S` receives the `req`, records the **`mid`**.
- `S` sends a `resp` with the  **`mid`**.
- `M` receives the `resp` and matches it with the recorded **`mid`**.

**New Design:**

- `M` sends a `req` with a **`mid`**.
- `S` receives the `req` and responds with `{mid, sid}` .
- `M` matches it with the **`mid`** and updates its record with the received **`sid`**.
- `S` sends a `resp` with the its **`sid`**.
- `M` receives the `resp` and matches it with the recorded **`sid`**.

**Benefit:** The new design allows `S` to merge requests when new request enters.

## 3. Forwarding Mechanism

**Old Design:** Each address in the `ubuffer` is **unique**, so forwarding is straightforward based on a match.

**New Design:** 

* A single address may have up to two entries matched in the `ubuffer`.
* If it has two matched enties, it must be true that one entry is marked `inflight` and the other entry is marked `waitSame`. In this case, the forwarded data comes from the merged data of two entries, with the `inflight` entry being the older one.

## 4. Bug Fixes

1. In the `loadUnit`, `!tlbMiss` cannot be directly used as `tlbHit`, because when `tlbValid` is false, `!tlbMiss` can still be true.
2. `Uncache` state machine transition: The state indicating "**able to send requests**" (previously `s_refill_req`, now `s_inflight`) should not be triggered by `reqFire` but rather by `acquireFire`.

<img width="747" alt="image" src="https://github.com/user-attachments/assets/75fbc761-1da8-43d9-a0e6-615cc58cefef" />

# Evaluation

- ✅ timing
- ✅ performance

| Type           | 4B*1000 | Speedup1-IO | 1B*4096 | Speedup2-IO |
| -------------- | ------- | ----------- | ------- | ----------- |
| IO             | 51026   | 1           | 208149  | 1.00        |
| NC             | 42343   | 1.21        | 169248  | 1.23        |
| NC+OT          | 20379   | 2.50        | 160101  | 1.30        |
| NC+OT+mergeOpt | 16308   | 3.13        | 126369  | 1.65        |
| cache          | 1298    | 39.31       | 4410    | 47.20       |
