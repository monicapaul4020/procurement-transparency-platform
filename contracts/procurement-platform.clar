;; Procurement Transparency Platform
;; A blockchain-based system for managing public procurement with full transparency

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-deadline-passed (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-procurement-closed (err u107))
(define-constant err-procurement-open (err u108))
(define-constant err-already-awarded (err u109))
(define-constant err-invalid-score (err u110))
(define-constant err-not-evaluator (err u111))
(define-constant err-self-award (err u112))
(define-constant err-bid-not-found (err u113))
(define-constant err-invalid-period (err u114))

;; Procurement status types
(define-constant status-open u1)
(define-constant status-closed u2)
(define-constant status-awarded u3)
(define-constant status-cancelled u4)

;; Bid status types
(define-constant bid-status-submitted u1)
(define-constant bid-status-evaluated u2)
(define-constant bid-status-disqualified u3)
(define-constant bid-status-withdrawn u4)
(define-constant bid-status-won u5)

;; Data Variables
(define-data-var procurement-counter uint u0)
(define-data-var bid-counter uint u0)
(define-data-var challenge-counter uint u0)

;; Data Maps
(define-map procurements
  uint
  {
    authority: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    budget: uint,
    open-date: uint,
    close-date: uint,
    status: uint,
    winner-bid: (optional uint),
    award-justification: (optional (string-ascii 500)),
    total-bids: uint,
    created-at: uint
  }
)

(define-map bids
  uint
  {
    procurement-id: uint,
    vendor: principal,
    amount: uint,
    proposal: (string-ascii 500),
    submitted-at: uint,
    evaluation-score: (optional uint),
    status: uint,
    evaluator: (optional principal),
    disqualification-reason: (optional (string-ascii 200))
  }
)

(define-map vendor-profiles
  principal
  {
    name: (string-ascii 100),
    registration-number: (string-ascii 50),
    total-bids: uint,
    won-contracts: uint,
    registered-at: uint
  }
)

(define-map authorized-evaluators principal bool)

(define-map procurement-bids
  { procurement-id: uint, bid-id: uint }
  bool
)

(define-map vendor-bid-history
  { vendor: principal, bid-id: uint }
  bool
)

(define-map challenges
  uint
  {
    procurement-id: uint,
    challenger: principal,
    reason: (string-ascii 500),
    submitted-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 500))
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-procurement-authority (procurement-id uint))
  (match (map-get? procurements procurement-id)
    procurement (is-eq tx-sender (get authority procurement))
    false
  )
)

(define-read-only (is-authorized-evaluator (evaluator principal))
  (default-to false (map-get? authorized-evaluators evaluator))
)

;; Administrative Functions
(define-public (add-evaluator (evaluator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-evaluators evaluator true))
  )
)

(define-public (remove-evaluator (evaluator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-delete authorized-evaluators evaluator))
  )
)

;; Procurement Management Functions
(define-public (create-procurement 
  (budget uint)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (open-period uint)
  (close-period uint))
  (let
    (
      (new-id (+ (var-get procurement-counter) u1))
    )
    (asserts! (> budget u0) err-invalid-amount)
    (asserts! (> close-period open-period) err-invalid-period)
    (map-set procurements new-id
      {
        authority: tx-sender,
        title: title,
        description: description,
        budget: budget,
        open-date: (+ stacks-block-height open-period),
        close-date: (+ stacks-block-height close-period),
        status: status-open,
        winner-bid: none,
        award-justification: none,
        total-bids: u0,
        created-at: stacks-block-height
      }
    )
    (var-set procurement-counter new-id)
    (ok new-id)
  )
)

(define-public (close-procurement (procurement-id uint))
  (let
    (
      (procurement (unwrap! (map-get? procurements procurement-id) err-not-found))
    )
    (asserts! (is-procurement-authority procurement-id) err-unauthorized)
    (asserts! (is-eq (get status procurement) status-open) err-invalid-status)
    (asserts! (>= stacks-block-height (get close-date procurement)) err-deadline-passed)
    (ok (map-set procurements procurement-id
      (merge procurement { status: status-closed })
    ))
  )
)

(define-public (cancel-procurement (procurement-id uint) (reason (string-ascii 500)))
  (let
    (
      (procurement (unwrap! (map-get? procurements procurement-id) err-not-found))
    )
    (asserts! (is-procurement-authority procurement-id) err-unauthorized)
    (asserts! (is-eq (get status procurement) status-open) err-invalid-status)
    (ok (map-set procurements procurement-id
      (merge procurement { status: status-cancelled })
    ))
  )
)

(define-public (award-contract 
  (bid-id uint)
  (justification (string-ascii 500)))
  (let
    (
      (bid (unwrap! (map-get? bids bid-id) err-bid-not-found))
      (procurement-id (get procurement-id bid))
      (procurement (unwrap! (map-get? procurements procurement-id) err-not-found))
      (vendor (get vendor bid))
    )
    (asserts! (is-procurement-authority procurement-id) err-unauthorized)
    (asserts! (is-eq (get status procurement) status-closed) err-procurement-open)
    (asserts! (is-none (get winner-bid procurement)) err-already-awarded)
    (asserts! (is-eq (get status bid) bid-status-evaluated) err-invalid-status)
    (asserts! (not (is-eq tx-sender vendor)) err-self-award)
    (map-set procurements procurement-id
      (merge procurement 
        { 
          status: status-awarded,
          winner-bid: (some bid-id),
          award-justification: (some justification)
        }
      )
    )
    (map-set bids bid-id
      (merge bid { status: bid-status-won })
    )
    (match (map-get? vendor-profiles vendor)
      profile (map-set vendor-profiles vendor
        (merge profile { won-contracts: (+ (get won-contracts profile) u1) })
      )
      true
    )
    (ok true)
  )
)

;; Vendor Operations
(define-public (update-vendor-profile
  (name (string-ascii 100))
  (registration-number (string-ascii 50)))
  (let
    (
      (existing-profile (map-get? vendor-profiles tx-sender))
    )
    (match existing-profile
      profile (ok (map-set vendor-profiles tx-sender
        (merge profile 
          { 
            name: name,
            registration-number: registration-number
          }
        )
      ))
      (ok (map-set vendor-profiles tx-sender
        {
          name: name,
          registration-number: registration-number,
          total-bids: u0,
          won-contracts: u0,
          registered-at: stacks-block-height
        }
      ))
    )
  )
)

(define-public (submit-bid
  (procurement-id uint)
  (amount uint)
  (proposal (string-ascii 500)))
  (let
    (
      (procurement (unwrap! (map-get? procurements procurement-id) err-not-found))
      (new-bid-id (+ (var-get bid-counter) u1))
    )
    (asserts! (is-eq (get status procurement) status-open) err-procurement-closed)
    (asserts! (>= stacks-block-height (get open-date procurement)) err-deadline-passed)
    (asserts! (< stacks-block-height (get close-date procurement)) err-deadline-passed)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get budget procurement)) err-invalid-amount)
    (map-set bids new-bid-id
      {
        procurement-id: procurement-id,
        vendor: tx-sender,
        amount: amount,
        proposal: proposal,
        submitted-at: stacks-block-height,
        evaluation-score: none,
        status: bid-status-submitted,
        evaluator: none,
        disqualification-reason: none
      }
    )
    (map-set procurement-bids { procurement-id: procurement-id, bid-id: new-bid-id } true)
    (map-set vendor-bid-history { vendor: tx-sender, bid-id: new-bid-id } true)
    (map-set procurements procurement-id
      (merge procurement { total-bids: (+ (get total-bids procurement) u1) })
    )
    (match (map-get? vendor-profiles tx-sender)
      profile (map-set vendor-profiles tx-sender
        (merge profile { total-bids: (+ (get total-bids profile) u1) })
      )
      true
    )
    (var-set bid-counter new-bid-id)
    (ok new-bid-id)
  )
)

(define-public (withdraw-bid (bid-id uint))
  (let
    (
      (bid (unwrap! (map-get? bids bid-id) err-bid-not-found))
      (procurement (unwrap! (map-get? procurements (get procurement-id bid)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get vendor bid)) err-unauthorized)
    (asserts! (is-eq (get status bid) bid-status-submitted) err-invalid-status)
    (asserts! (< stacks-block-height (get close-date procurement)) err-deadline-passed)
    (ok (map-set bids bid-id
      (merge bid { status: bid-status-withdrawn })
    ))
  )
)

;; Evaluation Functions
(define-public (evaluate-bid (bid-id uint) (score uint))
  (let
    (
      (bid (unwrap! (map-get? bids bid-id) err-bid-not-found))
      (procurement (unwrap! (map-get? procurements (get procurement-id bid)) err-not-found))
    )
    (asserts! (or (is-authorized-evaluator tx-sender) (is-procurement-authority (get procurement-id bid))) err-not-evaluator)
    (asserts! (is-eq (get status procurement) status-closed) err-procurement-open)
    (asserts! (is-eq (get status bid) bid-status-submitted) err-invalid-status)
    (asserts! (<= score u100) err-invalid-score)
    (ok (map-set bids bid-id
      (merge bid 
        { 
          evaluation-score: (some score),
          status: bid-status-evaluated,
          evaluator: (some tx-sender)
        }
      )
    ))
  )
)

(define-public (disqualify-bid (bid-id uint) (reason (string-ascii 200)))
  (let
    (
      (bid (unwrap! (map-get? bids bid-id) err-bid-not-found))
      (procurement (unwrap! (map-get? procurements (get procurement-id bid)) err-not-found))
    )
    (asserts! (or (is-authorized-evaluator tx-sender) (is-procurement-authority (get procurement-id bid))) err-not-evaluator)
    (asserts! (not (is-eq (get status bid) bid-status-won)) err-already-awarded)
    (ok (map-set bids bid-id
      (merge bid 
        { 
          status: bid-status-disqualified,
          disqualification-reason: (some reason)
        }
      )
    ))
  )
)

;; Challenge Mechanism
(define-public (challenge-decision
  (procurement-id uint)
  (reason (string-ascii 500)))
  (let
    (
      (procurement (unwrap! (map-get? procurements procurement-id) err-not-found))
      (new-challenge-id (+ (var-get challenge-counter) u1))
    )
    (asserts! (is-eq (get status procurement) status-awarded) err-invalid-status)
    (map-set challenges new-challenge-id
      {
        procurement-id: procurement-id,
        challenger: tx-sender,
        reason: reason,
        submitted-at: stacks-block-height,
        resolved: false,
        resolution: none
      }
    )
    (var-set challenge-counter new-challenge-id)
    (ok new-challenge-id)
  )
)

(define-public (resolve-challenge
  (challenge-id uint)
  (resolution (string-ascii 500)))
  (let
    (
      (challenge (unwrap! (map-get? challenges challenge-id) err-not-found))
      (procurement-id (get procurement-id challenge))
    )
    (asserts! (or (is-contract-owner) (is-procurement-authority procurement-id)) err-unauthorized)
    (asserts! (not (get resolved challenge)) err-invalid-status)
    (ok (map-set challenges challenge-id
      (merge challenge
        {
          resolved: true,
          resolution: (some resolution)
        }
      )
    ))
  )
)

;; Read-Only Functions
(define-read-only (get-procurement (procurement-id uint))
  (map-get? procurements procurement-id)
)

(define-read-only (get-bid (bid-id uint))
  (map-get? bids bid-id)
)

(define-read-only (get-vendor-profile (vendor principal))
  (map-get? vendor-profiles vendor)
)

(define-read-only (get-challenge (challenge-id uint))
  (map-get? challenges challenge-id)
)

(define-read-only (get-procurement-count)
  (var-get procurement-counter)
)

(define-read-only (get-bid-count)
  (var-get bid-counter)
)

(define-read-only (get-challenge-count)
  (var-get challenge-counter)
)

(define-read-only (is-bid-for-procurement (procurement-id uint) (bid-id uint))
  (default-to false (map-get? procurement-bids { procurement-id: procurement-id, bid-id: bid-id }))
)

(define-read-only (is-vendor-bid (vendor principal) (bid-id uint))
  (default-to false (map-get? vendor-bid-history { vendor: vendor, bid-id: bid-id }))
)

(define-read-only (get-procurement-status (procurement-id uint))
  (match (map-get? procurements procurement-id)
    procurement (ok (get status procurement))
    err-not-found
  )
)

(define-read-only (get-bid-status (bid-id uint))
  (match (map-get? bids bid-id)
    bid (ok (get status bid))
    err-not-found
  )
)

(define-read-only (can-submit-bid (procurement-id uint))
  (match (map-get? procurements procurement-id)
    procurement
      (and
        (is-eq (get status procurement) status-open)
        (>= stacks-block-height (get open-date procurement))
        (< stacks-block-height (get close-date procurement))
      )
    false
  )
)

;; title: procurement-platform
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

