;; title: gallery-oracle
;; version: 1.0.0
;; summary: Oracle contract for feeding and aggregating off-chain data for gallery operations
;; description: Provides secure price feeds, data validation, and trustless aggregation for the autonomous gallery system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PRICE (err u101))
(define-constant ERR-STALE-DATA (err u102))
(define-constant ERR-ORACLE-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-THRESHOLD (err u105))
(define-constant ERR-INSUFFICIENT-ORACLES (err u106))
(define-constant MAX-STALENESS u1000)
(define-constant MIN-ORACLES u3)

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var oracle-count uint u0)
(define-data-var consensus-threshold uint u2)
(define-data-var update-counter uint u0)
(define-data-var emergency-pause bool false)

;; Data Maps
(define-map authorized-oracles principal bool)
(define-map oracle-data
  principal
  {
    last-update: uint,
    total-updates: uint,
    active: bool
  }
)

(define-map price-feeds
  {asset: (string-ascii 32)}
  {
    price: uint,
    timestamp: uint,
    oracle: principal,
    confidence: uint
  }
)

(define-map aggregated-prices
  {asset: (string-ascii 32)}
  {
    median-price: uint,
    last-updated: uint,
    update-count: uint,
    contributing-oracles: uint
  }
)

(define-map oracle-submissions
  {oracle: principal, asset: (string-ascii 32), round: uint}
  {price: uint, timestamp: uint}
)

;; Private Functions

(define-private (is-authorized (caller principal))
  (default-to false (map-get? authorized-oracles caller))
)

(define-private (is-admin (caller principal))
  (is-eq caller (var-get contract-admin))
)

(define-private (calculate-median (price-a uint) (price-b uint) (price-c uint))
  (let
    (
      (sorted (sort-prices price-a price-b price-c))
    )
    (get middle sorted)
  )
)

(define-private (sort-prices (a uint) (b uint) (c uint))
  (if (<= a b)
    (if (<= b c)
      {low: a, middle: b, high: c}
      (if (<= a c)
        {low: a, middle: c, high: b}
        {low: c, middle: a, high: b}
      )
    )
    (if (<= a c)
      {low: b, middle: a, high: c}
      (if (<= b c)
        {low: b, middle: c, high: a}
        {low: c, middle: b, high: a}
      )
    )
  )
)

(define-private (is-data-fresh (timestamp uint))
  (<= (- stacks-block-height timestamp) MAX-STALENESS)
)

(define-private (update-oracle-stats (oracle principal))
  (let
    (
      (current-data (default-to
        {last-update: u0, total-updates: u0, active: true}
        (map-get? oracle-data oracle)
      ))
    )
    (map-set oracle-data oracle
      (merge current-data
        {
          last-update: stacks-block-height,
          total-updates: (+ (get total-updates current-data) u1)
        }
      )
    )
  )
)

;; Public Functions

(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-authorized oracle)) ERR-ALREADY-EXISTS)
    (map-set authorized-oracles oracle true)
    (map-set oracle-data oracle
      {last-update: u0, total-updates: u0, active: true}
    )
    (var-set oracle-count (+ (var-get oracle-count) u1))
    (ok true)
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized oracle) ERR-ORACLE-NOT-FOUND)
    (map-set authorized-oracles oracle false)
    (map-set oracle-data oracle
      (merge
        (unwrap-panic (map-get? oracle-data oracle))
        {active: false}
      )
    )
    (var-set oracle-count (- (var-get oracle-count) u1))
    (ok true)
  )
)

(define-public (submit-price (asset (string-ascii 32)) (price uint) (confidence uint))
  (begin
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    (asserts! (<= confidence u100) ERR-INVALID-PRICE)
    
    (map-set price-feeds
      {asset: asset}
      {
        price: price,
        timestamp: stacks-block-height,
        oracle: tx-sender,
        confidence: confidence
      }
    )
    
    (map-set oracle-submissions
      {oracle: tx-sender, asset: asset, round: (var-get update-counter)}
      {price: price, timestamp: stacks-block-height}
    )
    
    (update-oracle-stats tx-sender)
    (var-set update-counter (+ (var-get update-counter) u1))
    (ok true)
  )
)

(define-public (aggregate-price (asset (string-ascii 32)) (oracle-a principal) (oracle-b principal) (oracle-c principal))
  (begin
    (asserts! (>= (var-get oracle-count) MIN-ORACLES) ERR-INSUFFICIENT-ORACLES)
    
    (let
      (
        (round (var-get update-counter))
        (price-a (unwrap! (map-get? oracle-submissions {oracle: oracle-a, asset: asset, round: round}) ERR-ORACLE-NOT-FOUND))
        (price-b (unwrap! (map-get? oracle-submissions {oracle: oracle-b, asset: asset, round: round}) ERR-ORACLE-NOT-FOUND))
        (price-c (unwrap! (map-get? oracle-submissions {oracle: oracle-c, asset: asset, round: round}) ERR-ORACLE-NOT-FOUND))
        (median (calculate-median (get price price-a) (get price price-b) (get price price-c)))
      )
      
      (asserts! (is-data-fresh (get timestamp price-a)) ERR-STALE-DATA)
      (asserts! (is-data-fresh (get timestamp price-b)) ERR-STALE-DATA)
      (asserts! (is-data-fresh (get timestamp price-c)) ERR-STALE-DATA)
      
      (map-set aggregated-prices
        {asset: asset}
        {
          median-price: median,
          last-updated: stacks-block-height,
          update-count: (+ (default-to u0 (get update-count (map-get? aggregated-prices {asset: asset}))) u1),
          contributing-oracles: u3
        }
      )
      (ok median)
    )
  )
)

(define-public (set-consensus-threshold (threshold uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= threshold u1) (<= threshold (var-get oracle-count))) ERR-INVALID-THRESHOLD)
    (var-set consensus-threshold threshold)
    (ok true)
  )
)

(define-public (toggle-emergency-pause)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set emergency-pause (not (var-get emergency-pause)))
    (ok (var-get emergency-pause))
  )
)

(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-price (asset (string-ascii 32)))
  (ok (map-get? aggregated-prices {asset: asset}))
)

(define-read-only (get-latest-feed (asset (string-ascii 32)))
  (ok (map-get? price-feeds {asset: asset}))
)

(define-read-only (get-oracle-info (oracle principal))
  (ok (map-get? oracle-data oracle))
)

(define-read-only (is-oracle-authorized (oracle principal))
  (ok (is-authorized oracle))
)

(define-read-only (get-consensus-threshold)
  (ok (var-get consensus-threshold))
)

(define-read-only (get-oracle-count)
  (ok (var-get oracle-count))
)

(define-read-only (get-admin)
  (ok (var-get contract-admin))
)

(define-read-only (is-paused)
  (ok (var-get emergency-pause))
)

(define-read-only (get-oracle-submission (oracle principal) (asset (string-ascii 32)) (round uint))
  (ok (map-get? oracle-submissions {oracle: oracle, asset: asset, round: round}))
)

