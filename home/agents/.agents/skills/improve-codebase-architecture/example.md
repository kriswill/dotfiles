# Two checkout paths disagree about when to reserve stock

A retry can reserve the last item twice because both callers check the order number before they ask the warehouse to reserve it.

## Scope

Fictional shop · design exercise · revision A. Paths, observations and the decision record are examples, not findings about an existing project. The review covers checkout and refunds, not payment processing.

Read the boxes from top to bottom. A solid box is a module, a dashed box is a seam. Orange marks a decision that leaked into a caller. Aqua marks the module that could own it.

## Stock reservation

**Strong**

`web/checkout.ts` and `jobs/retry.ts` each check for an existing reservation, then call `warehouse.ts`. A concurrent retry can arrive between those two operations. The warehouse module adds no knowledge to the write.

```before
Checkout or retry
! Caller checks the order number
~ Warehouse write
Reservation recorded
```

```after
Checkout or retry
~ Reserve stock for an order
+ Warehouse checks and writes atomically
Reservation recorded
```

**Deletion test.** Removing the forwarding step loses nothing. Move the decision rather than just renaming the call. The warehouse becomes the one place to change the retry rule, and both callers benefit.

**Test.** Start two attempts for one order with a single item left. Require one reservation and the same outcome for both callers. A test of the lookup alone cannot demonstrate this.

**Trade-off.** The store must support an atomic decision. If the backing store cannot provide that guarantee, the proposed diagram promises too much.

## Refund eligibility

**Worth exploring**

`support/refund.ts` and `web/returns.ts` both decide whether the return window has closed. The example support path uses the invoice date; the website uses the delivery date.

```before
Support or website
! Each chooses its own start date
~ Refund request
Accept or decline
```

```after
Support or website
~ Assess the return
+ Returns applies the agreed policy
Accept or decline
```

**Counterexample.** ADR-12 gives support a separate exception for damaged goods. Deleting that distinction could erase a valid policy. Check an ordinary return and a damaged return on the last eligible day before centralizing anything. Leave them separate if both dates are intentional.

## Top recommendation

Start with [stock reservation](#stock-reservation). Both callers need the same guarantee. First try to reproduce the overlapping retry at the warehouse seam. If the store already prevents duplicate reservations, downgrade the proposal and check whether either caller still needs its preflight lookup.
