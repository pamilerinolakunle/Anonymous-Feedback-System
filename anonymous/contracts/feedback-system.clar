;; Anonymous Feedback System Smart Contract
;; A comprehensive system for anonymous feedback with moderation and reputation tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-not-moderator (err u106))
(define-constant err-invalid-principal (err u107))
(define-constant err-invalid-amount (err u108))

(define-constant max-reputation-change 100)
(define-constant min-reputation-limit -1000)
(define-constant max-reputation-limit 10000)
(define-constant max-feedback-cost u1000000)

;; Data Variables
(define-data-var feedback-nonce uint u0)
(define-data-var min-reputation int 0)
(define-data-var feedback-cost uint u0)

;; Data Maps
(define-map feedbacks
    uint
    {
        category: (string-ascii 50),
        content: (string-utf8 500),
        timestamp: uint,
        upvotes: uint,
        downvotes: uint,
        status: (string-ascii 20),
        reputation-impact: int
    }
)

(define-map user-reputation principal int)
(define-map moderators principal bool)
(define-map feedback-votes {feedback-id: uint, voter: principal} bool)
(define-map category-stats (string-ascii 50) {total: uint, active: uint})
(define-map feedback-tags uint (list 5 (string-ascii 30)))

;; Private Functions
(define-private (is-moderator (user principal))
    (default-to false (map-get? moderators user))
)

(define-private (get-reputation (user principal))
    (default-to 0 (map-get? user-reputation user))
)

(define-private (update-reputation (user principal) (change int))
    (let ((current-rep (get-reputation user)))
        (map-set user-reputation user (+ current-rep change))
    )
)

(define-private (increment-category-stats (category (string-ascii 50)))
    (let ((stats (default-to {total: u0, active: u0} 
                  (map-get? category-stats category))))
        (map-set category-stats category 
            {total: (+ (get total stats) u1),
             active: (+ (get active stats) u1)})
    )
)

(define-private (has-voted (feedback-id uint) (voter principal))
    (default-to false 
        (map-get? feedback-votes {feedback-id: feedback-id, voter: voter}))
)

(define-private (is-valid-tag-list (tags (list 5 (string-ascii 30))))
    (let ((tag-count (len tags)))
        (and (<= tag-count u5) (>= tag-count u0))
    )
)

(define-private (is-valid-status (status (string-ascii 20)))
    (or (is-eq status "pending")
        (or (is-eq status "approved")
            (or (is-eq status "rejected")
                (is-eq status "archived"))))
)

;; Public Functions

;; Submit anonymous feedback
(define-public (submit-feedback 
    (category (string-ascii 50)) 
    (content (string-utf8 500))
    (tags (list 5 (string-ascii 30))))
    (let ((feedback-id (+ (var-get feedback-nonce) u1))
          (sender-rep (get-reputation tx-sender)))
        (asserts! (>= sender-rep (var-get min-reputation)) err-unauthorized)
        (asserts! (> (len content) u0) err-invalid-input)
        (asserts! (<= (len content) u500) err-invalid-input)
        (asserts! (> (len category) u0) err-invalid-input)
        (asserts! (<= (len category) u50) err-invalid-input)
        (asserts! (is-valid-tag-list tags) err-invalid-input)
        
        (map-set feedbacks feedback-id {
            category: category,
            content: content,
            timestamp: block-height,
            upvotes: u0,
            downvotes: u0,
            status: "pending",
            reputation-impact: 0
        })
        
        (map-set feedback-tags feedback-id tags)
        (increment-category-stats category)
        (var-set feedback-nonce feedback-id)
        (ok feedback-id)
    )
)

;; Vote on feedback (upvote or downvote)
(define-public (vote-feedback (feedback-id uint) (upvote bool))
    (let ((feedback (unwrap! (map-get? feedbacks feedback-id) err-not-found)))
        (asserts! (> feedback-id u0) err-invalid-input)
        (asserts! (<= feedback-id (var-get feedback-nonce)) err-not-found)
        (asserts! (not (has-voted feedback-id tx-sender)) err-already-voted)
        
        (if upvote
            (map-set feedbacks feedback-id (merge feedback 
                {upvotes: (+ (get upvotes feedback) u1)}))
            (map-set feedbacks feedback-id (merge feedback 
                {downvotes: (+ (get downvotes feedback) u1)}))
        )
        
        (map-set feedback-votes 
            {feedback-id: feedback-id, voter: tx-sender} true)
        (ok true)
    )
)

;; Moderate feedback (moderator only)
(define-public (moderate-feedback 
    (feedback-id uint) 
    (new-status (string-ascii 20))
    (rep-impact int))
    (let ((feedback (unwrap! (map-get? feedbacks feedback-id) err-not-found)))
        (asserts! (is-moderator tx-sender) err-not-moderator)
        (asserts! (> feedback-id u0) err-invalid-input)
        (asserts! (<= feedback-id (var-get feedback-nonce)) err-not-found)
        (asserts! (is-valid-status new-status) err-invalid-input)
        (asserts! (>= rep-impact (* -1 max-reputation-change)) err-invalid-input)
        (asserts! (<= rep-impact max-reputation-change) err-invalid-input)
        
        (map-set feedbacks feedback-id (merge feedback {
            status: new-status,
            reputation-impact: rep-impact
        }))
        (ok true)
    )
)

;; Add moderator (owner only)
(define-public (add-moderator (moderator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (is-eq moderator contract-owner)) err-invalid-principal)
        (asserts! (is-standard moderator) err-invalid-principal)
        (ok (map-set moderators moderator true))
    )
)

;; Remove moderator (owner only)
(define-public (remove-moderator (moderator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-standard moderator) err-invalid-principal)
        (asserts! (is-some (map-get? moderators moderator)) err-not-found)
        (ok (map-delete moderators moderator))
    )
)

;; Update user reputation manually (moderator only)
(define-public (adjust-reputation (user principal) (change int))
    (let ((current-rep (get-reputation user))
          (new-rep (+ current-rep change)))
        (asserts! (is-moderator tx-sender) err-not-moderator)
        (asserts! (is-standard user) err-invalid-principal)
        (asserts! (>= change (* -1 max-reputation-change)) err-invalid-amount)
        (asserts! (<= change max-reputation-change) err-invalid-amount)
        (asserts! (>= new-rep min-reputation-limit) err-invalid-amount)
        (asserts! (<= new-rep max-reputation-limit) err-invalid-amount)
        (update-reputation user change)
        (ok true)
    )
)

;; Set minimum reputation required (owner only)
(define-public (set-min-reputation (new-min int))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (>= new-min min-reputation-limit) err-invalid-input)
        (asserts! (<= new-min max-reputation-limit) err-invalid-input)
        (ok (var-set min-reputation new-min))
    )
)

;; Set feedback submission cost (owner only)
(define-public (set-feedback-cost (cost uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= cost max-feedback-cost) err-invalid-amount)
        (ok (var-set feedback-cost cost))
    )
)

;; Read-only Functions

;; Get feedback details
(define-read-only (get-feedback (feedback-id uint))
    (map-get? feedbacks feedback-id)
)

;; Get feedback tags
(define-read-only (get-feedback-tags (feedback-id uint))
    (map-get? feedback-tags feedback-id)
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (ok (get-reputation user))
)

;; Check if user is moderator
(define-read-only (check-moderator (user principal))
    (ok (is-moderator user))
)

;; Get category statistics
(define-read-only (get-category-stats (category (string-ascii 50)))
    (map-get? category-stats category)
)

;; Get total feedback count
(define-read-only (get-feedback-count)
    (ok (var-get feedback-nonce))
)

;; Get feedback score
(define-read-only (get-feedback-score (feedback-id uint))
    (match (map-get? feedbacks feedback-id)
        feedback (ok (- (get upvotes feedback) (get downvotes feedback)))
        err-not-found
    )
)

;; Check if user has voted on feedback
(define-read-only (has-user-voted (feedback-id uint) (user principal))
    (ok (has-voted feedback-id user))
)

;; Get minimum reputation requirement
(define-read-only (get-min-reputation)
    (ok (var-get min-reputation))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok contract-owner)
)

;; Get feedback cost
(define-read-only (get-feedback-cost)
    (ok (var-get feedback-cost))
)

;; Batch get feedbacks (get multiple feedbacks at once)
(define-read-only (get-feedbacks-batch (ids (list 10 uint)))
    (ok (map get-feedback ids))
)

;; Get feedback status
(define-read-only (get-feedback-status (feedback-id uint))
    (match (map-get? feedbacks feedback-id)
        feedback (ok (get status feedback))
        err-not-found
    )
)

;; Validate feedback exists
(define-read-only (feedback-exists (feedback-id uint))
    (ok (is-some (map-get? feedbacks feedback-id)))
)