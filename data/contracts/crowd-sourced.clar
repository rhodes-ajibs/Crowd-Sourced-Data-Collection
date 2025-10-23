;; Crowd-Sourced Data Collection Smart Contract
;; Enables creation of data collection campaigns with validation and rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-campaign-inactive (err u105))
(define-constant err-already-submitted (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-no-submissions (err u109))
(define-constant err-already-validated (err u110))

;; Data Variables
(define-data-var campaign-nonce uint u0)
(define-data-var submission-nonce uint u0)
(define-data-var platform-fee-percent uint u5) ;; 5% platform fee

;; Data Maps
(define-map campaigns
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    reward-per-submission: uint,
    total-budget: uint,
    remaining-budget: uint,
    min-submissions: uint,
    max-submissions: uint,
    current-submissions: uint,
    is-active: bool,
    created-at: uint,
    expires-at: uint
  }
)

(define-map submissions
  uint
  {
    campaign-id: uint,
    contributor: principal,
    data-hash: (string-ascii 64),
    ipfs-cid: (string-ascii 100),
    submitted-at: uint,
    is-validated: bool,
    is-approved: bool,
    validator: (optional principal),
    reward-paid: bool
  }
)

(define-map campaign-contributors
  {campaign-id: uint, contributor: principal}
  {submission-count: uint, total-earned: uint}
)

(define-map user-reputation
  principal
  {total-submissions: uint, approved-submissions: uint, total-earned: uint}
)

;; Read-only functions
(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns campaign-id)
)

(define-read-only (get-submission (submission-id uint))
  (map-get? submissions submission-id)
)

(define-read-only (get-contributor-stats (campaign-id uint) (contributor principal))
  (default-to {submission-count: u0, total-earned: u0}
    (map-get? campaign-contributors {campaign-id: campaign-id, contributor: contributor}))
)

(define-read-only (get-user-reputation (user principal))
  (default-to {total-submissions: u0, approved-submissions: u0, total-earned: u0}
    (map-get? user-reputation user))
)

(define-read-only (get-campaign-nonce)
  (var-get campaign-nonce)
)

(define-read-only (get-submission-nonce)
  (var-get submission-nonce)
)

(define-read-only (calculate-reward (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign
    (let ((fee (/ (* (get reward-per-submission campaign) (var-get platform-fee-percent)) u100)))
      (ok {gross-reward: (get reward-per-submission campaign), 
           platform-fee: fee, 
           net-reward: (- (get reward-per-submission campaign) fee)}))
    err-not-found)
)

;; Public functions
(define-public (create-campaign 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (reward-per-submission uint)
  (min-submissions uint)
  (max-submissions uint)
  (duration-blocks uint))
  (let
    (
      (campaign-id (+ (var-get campaign-nonce) u1))
      (total-budget (* reward-per-submission max-submissions))
      (expires-at (+ block-height duration-blocks))
    )
    (asserts! (> reward-per-submission u0) err-invalid-amount)
    (asserts! (> max-submissions min-submissions) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    (try! (stx-transfer? total-budget tx-sender (as-contract tx-sender)))
    (map-set campaigns campaign-id {
      creator: tx-sender,
      title: title,
      description: description,
      reward-per-submission: reward-per-submission,
      total-budget: total-budget,
      remaining-budget: total-budget,
      min-submissions: min-submissions,
      max-submissions: max-submissions,
      current-submissions: u0,
      is-active: true,
      created-at: block-height,
      expires-at: expires-at
    })
    (var-set campaign-nonce campaign-id)
    (ok campaign-id))
)

(define-public (submit-data 
  (campaign-id uint)
  (data-hash (string-ascii 64))
  (ipfs-cid (string-ascii 100)))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (submission-id (+ (var-get submission-nonce) u1))
      (contributor-stats (get-contributor-stats campaign-id tx-sender))
    )
    (asserts! (get is-active campaign) err-campaign-inactive)
    (asserts! (< block-height (get expires-at campaign)) err-campaign-inactive)
    (asserts! (< (get current-submissions campaign) (get max-submissions campaign)) err-invalid-amount)
    (asserts! (> (len data-hash) u0) err-invalid-amount)
    (asserts! (> (len ipfs-cid) u0) err-invalid-amount)
    
    (map-set submissions submission-id {
      campaign-id: campaign-id,
      contributor: tx-sender,
      data-hash: data-hash,
      ipfs-cid: ipfs-cid,
      submitted-at: block-height,
      is-validated: false,
      is-approved: false,
      validator: none,
      reward-paid: false
    })
    
    (map-set campaigns campaign-id 
      (merge campaign {current-submissions: (+ (get current-submissions campaign) u1)}))
    
    (map-set campaign-contributors {campaign-id: campaign-id, contributor: tx-sender}
      {submission-count: (+ (get submission-count contributor-stats) u1),
       total-earned: (get total-earned contributor-stats)})
    
    (let ((user-rep (get-user-reputation tx-sender)))
      (map-set user-reputation tx-sender
        (merge user-rep {total-submissions: (+ (get total-submissions user-rep) u1)})))
    
    (var-set submission-nonce submission-id)
    (ok submission-id))
)

(define-public (validate-submission (submission-id uint) (approve bool))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
      (campaign (unwrap! (map-get? campaigns (get campaign-id submission)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (not (get is-validated submission)) err-already-validated)
    
    (map-set submissions submission-id
      (merge submission {
        is-validated: true,
        is-approved: approve,
        validator: (some tx-sender)
      }))
    
    (if approve
      (begin
        (let ((user-rep (get-user-reputation (get contributor submission))))
          (map-set user-reputation (get contributor submission)
            (merge user-rep {approved-submissions: (+ (get approved-submissions user-rep) u1)})))
        (ok true))
      (ok true)))
)

(define-public (claim-reward (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-not-found))
      (campaign (unwrap! (map-get? campaigns (get campaign-id submission)) err-not-found))
      (reward-calc (unwrap! (calculate-reward (get campaign-id submission)) err-invalid-amount))
      (net-reward (get net-reward reward-calc))
      (platform-fee (get platform-fee reward-calc))
    )
    (asserts! (is-eq tx-sender (get contributor submission)) err-unauthorized)
    (asserts! (get is-validated submission) err-invalid-status)
    (asserts! (get is-approved submission) err-invalid-status)
    (asserts! (not (get reward-paid submission)) err-already-exists)
    (asserts! (>= (get remaining-budget campaign) (get reward-per-submission campaign)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? net-reward tx-sender (get contributor submission))))
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    (map-set submissions submission-id (merge submission {reward-paid: true}))
    (map-set campaigns (get campaign-id submission)
      (merge campaign {remaining-budget: (- (get remaining-budget campaign) (get reward-per-submission campaign))}))
    
    (let 
      (
        (contributor-stats (get-contributor-stats (get campaign-id submission) (get contributor submission)))
        (user-rep (get-user-reputation (get contributor submission)))
      )
      (map-set campaign-contributors 
        {campaign-id: (get campaign-id submission), contributor: (get contributor submission)}
        {submission-count: (get submission-count contributor-stats),
         total-earned: (+ (get total-earned contributor-stats) net-reward)})
      (map-set user-reputation (get contributor submission)
        (merge user-rep {total-earned: (+ (get total-earned user-rep) net-reward)})))
    
    (ok net-reward))
)

(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (get is-active campaign) err-campaign-inactive)
    
    (map-set campaigns campaign-id (merge campaign {is-active: false}))
    
    (if (> (get remaining-budget campaign) u0)
      (as-contract (stx-transfer? (get remaining-budget campaign) tx-sender (get creator campaign)))
      (ok true)))
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-amount)
    (var-set platform-fee-percent new-fee)
    (ok true))
)

(define-public (emergency-withdraw (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (get remaining-budget campaign) u0) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? (get remaining-budget campaign) tx-sender contract-owner)))
    (map-set campaigns campaign-id (merge campaign {remaining-budget: u0, is-active: false}))
    (ok true))
)