;; Oracle Registry Contract
;; On-chain registry maintaining records for oracle and proofs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-proof (err u104))
(define-constant err-expired-data (err u105))
(define-constant err-inactive-feed (err u106))

;; Data Variables
(define-data-var feed-nonce uint u0)
(define-data-var registry-active bool true)
(define-data-var data-validity-period uint u144)

;; Data Maps
(define-map data-feeds
  { feed-id: uint }
  {
    name: (string-ascii 50),
    provider: principal,
    created-at: uint,
    active: bool,
    data-hash: (buff 32)
  }
)

(define-map data-records
  { feed-id: uint, record-id: uint }
  {
    data-value: uint,
    data-hash: (buff 32),
    timestamp: uint,
    proof: (buff 65),
    verified: bool
  }
)

(define-map feed-record-count
  { feed-id: uint }
  { count: uint }
)

(define-map oracle-providers
  { provider: principal }
  { authorized: bool, reputation: uint }
)

(define-map provider-feeds
  { provider: principal, index: uint }
  { feed-id: uint }
)

(define-map provider-feed-count
  { provider: principal }
  { count: uint }
)

(define-map proof-registry
  { proof-hash: (buff 32) }
  {
    feed-id: uint,
    record-id: uint,
    verified-at: uint
  }
)

;; Read-only functions
(define-read-only (get-feed (feed-id uint))
  (map-get? data-feeds { feed-id: feed-id })
)

(define-read-only (get-data-record (feed-id uint) (record-id uint))
  (map-get? data-records { feed-id: feed-id, record-id: record-id })
)

(define-read-only (get-record-count (feed-id uint))
  (default-to u0
    (get count (map-get? feed-record-count { feed-id: feed-id }))
  )
)

(define-read-only (is-provider (provider principal))
  (default-to false
    (get authorized (map-get? oracle-providers { provider: provider }))
  )
)

(define-read-only (get-provider-reputation (provider principal))
  (default-to u0
    (get reputation (map-get? oracle-providers { provider: provider }))
  )
)

(define-read-only (is-feed-active (feed-id uint))
  (default-to false
    (get active (map-get? data-feeds { feed-id: feed-id }))
  )
)

(define-read-only (get-provider-feed-count (provider principal))
  (default-to u0
    (get count (map-get? provider-feed-count { provider: provider }))
  )
)

(define-read-only (get-provider-feed (provider principal) (index uint))
  (map-get? provider-feeds { provider: provider, index: index })
)

(define-read-only (get-proof-entry (proof-hash (buff 32)))
  (map-get? proof-registry { proof-hash: proof-hash })
)

(define-read-only (is-registry-active)
  (var-get registry-active)
)

(define-read-only (get-data-validity-period)
  (var-get data-validity-period)
)

(define-read-only (get-feed-nonce)
  (var-get feed-nonce)
)

;; Private functions
(define-private (increment-feed-nonce)
  (let ((current (var-get feed-nonce)))
    (var-set feed-nonce (+ current u1))
    current
  )
)

;; Public functions
(define-public (register-feed (name (string-ascii 50)) (data-hash (buff 32)))
  (let
    (
      (feed-id (increment-feed-nonce))
      (provider-count (get-provider-feed-count tx-sender))
    )
    (asserts! (var-get registry-active) err-unauthorized)
    (asserts! (is-provider tx-sender) err-unauthorized)
    
    (map-set data-feeds
      { feed-id: feed-id }
      {
        name: name,
        provider: tx-sender,
        created-at: burn-block-height,
        active: true,
        data-hash: data-hash
      }
    )
    
    (map-set provider-feeds
      { provider: tx-sender, index: provider-count }
      { feed-id: feed-id }
    )
    
    (map-set provider-feed-count
      { provider: tx-sender }
      { count: (+ provider-count u1) }
    )
    
    (ok feed-id)
  )
)

(define-public (submit-data (feed-id uint) (data-value uint) (data-hash (buff 32)) (proof (buff 65)))
  (let
    (
      (feed-data (unwrap! (get-feed feed-id) err-not-found))
      (record-count (get-record-count feed-id))
    )
    (asserts! (var-get registry-active) err-unauthorized)
    (asserts! (is-eq tx-sender (get provider feed-data)) err-unauthorized)
    (asserts! (get active feed-data) err-inactive-feed)
    
    (map-set data-records
      { feed-id: feed-id, record-id: record-count }
      {
        data-value: data-value,
        data-hash: data-hash,
        timestamp: burn-block-height,
        proof: proof,
        verified: false
      }
    )
    
    (map-set feed-record-count
      { feed-id: feed-id }
      { count: (+ record-count u1) }
    )
    
    (ok record-count)
  )
)

(define-public (verify-data (feed-id uint) (record-id uint) (proof-hash (buff 32)))
  (let
    (
      (record-data (unwrap! (get-data-record feed-id record-id) err-not-found))
    )
    (asserts! (is-provider tx-sender) err-unauthorized)
    (asserts! (not (get verified record-data)) err-already-exists)
    
    ;; Verify proof hasn't been used
    (asserts! (is-none (get-proof-entry proof-hash)) err-already-exists)
    
    ;; Mark record as verified
    (map-set data-records
      { feed-id: feed-id, record-id: record-id }
      (merge record-data { verified: true })
    )
    
    ;; Register proof
    (map-set proof-registry
      { proof-hash: proof-hash }
      {
        feed-id: feed-id,
        record-id: record-id,
        verified-at: burn-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (deactivate-feed (feed-id uint))
  (let
    (
      (feed-data (unwrap! (get-feed feed-id) err-not-found))
    )
    (asserts!
      (or
        (is-eq tx-sender (get provider feed-data))
        (is-eq tx-sender contract-owner)
      )
      err-unauthorized
    )
    
    (map-set data-feeds
      { feed-id: feed-id }
      (merge feed-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (reactivate-feed (feed-id uint))
  (let
    (
      (feed-data (unwrap! (get-feed feed-id) err-not-found))
    )
    (asserts!
      (or
        (is-eq tx-sender (get provider feed-data))
        (is-eq tx-sender contract-owner)
      )
      err-unauthorized
    )
    
    (map-set data-feeds
      { feed-id: feed-id }
      (merge feed-data { active: true })
    )
    
    (ok true)
  )
)

(define-public (add-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set oracle-providers
      { provider: provider }
      { authorized: true, reputation: u100 }
    )
    
    (ok true)
  )
)

(define-public (remove-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set oracle-providers
      { provider: provider }
      { authorized: false, reputation: u0 }
    )
    
    (ok true)
  )
)

(define-public (update-reputation (provider principal) (new-reputation uint))
  (let
    (
      (provider-data (unwrap! (map-get? oracle-providers { provider: provider }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set oracle-providers
      { provider: provider }
      (merge provider-data { reputation: new-reputation })
    )
    
    (ok true)
  )
)

(define-public (toggle-registry)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set registry-active (not (var-get registry-active)))
    (ok (var-get registry-active))
  )
)

(define-public (set-data-validity-period (blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> blocks u0) err-invalid-proof)
    (var-set data-validity-period blocks)
    (ok true)
  )
)

;; title: oracle-registry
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

