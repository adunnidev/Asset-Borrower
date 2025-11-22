;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u1000))
(define-constant err-not-found (err u1001))
(define-constant err-already-listed (err u1002))
(define-constant err-not-available (err u1003))
(define-constant err-already-rented (err u1004))
(define-constant err-not-renter (err u1005))
(define-constant err-rental-active (err u1006))
(define-constant err-rental-expired (err u1007))
(define-constant err-insufficient-collateral (err u1008))
(define-constant err-invalid-parameters (err u1009))

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var rental-nonce uint u0)

;; Listing Status
(define-constant status-available u1)
(define-constant status-rented u2)
(define-constant status-unlisted u3)

;; Rental Status
(define-constant rental-active u1)
(define-constant rental-returned u2)
(define-constant rental-defaulted u3)

;; Data Maps
(define-map listings
    uint
    {
        owner: principal,
        nft-contract: principal,
        token-id: uint,
        daily-rate: uint,
        collateral-required: uint,
        min-duration: uint,
        max-duration: uint,
        status: uint,
        total-rentals: uint,
        total-earned: uint
    }
)

(define-map rentals
    uint
    {
        listing-id: uint,
        renter: principal,
        start-block: uint,
        end-block: uint,
        daily-rate: uint,
        total-cost: uint,
        collateral-amount: uint,
        status: uint,
        returned-at: (optional uint)
    }
)

(define-map owner-listings
    principal
    (list 30 uint)
)

(define-map renter-rentals
    principal
    (list 20 uint)
)

(define-map active-rental-by-listing
    uint
    uint
)

;; Private Functions
(define-private (calculate-rental-cost (daily-rate uint) (duration uint))
    (* daily-rate duration)
)

(define-private (is-rental-expired (rental-id uint))
    (match (map-get? rentals rental-id)
        rental (> stacks-block-height (get end-block rental))
        false
    )
)

;; Public Functions
(define-public (list-nft
    (nft-contract principal)
    (token-id uint)
    (daily-rate uint)
    (collateral-required uint)
    (min-duration uint)
    (max-duration uint)
)
    (let
        (
            (listing-id (var-get listing-nonce))
            (owner-list (default-to (list) (map-get? owner-listings tx-sender)))
        )
        (asserts! (> daily-rate u0) err-invalid-parameters)
        (asserts! (> collateral-required u0) err-invalid-parameters)
        (asserts! (and (> min-duration u0) (<= min-duration max-duration)) err-invalid-parameters)
        
        (map-set listings listing-id
            {
                owner: tx-sender,
                nft-contract: nft-contract,
                token-id: token-id,
                daily-rate: daily-rate,
                collateral-required: collateral-required,
                min-duration: min-duration,
                max-duration: max-duration,
                status: status-available,
                total-rentals: u0,
                total-earned: u0
            }
        )
        
        (map-set owner-listings tx-sender (unwrap-panic (as-max-len? (append owner-list listing-id) u30)))
        (var-set listing-nonce (+ listing-id u1))
        (ok listing-id)
    )
)

(define-public (rent-nft (listing-id uint) (duration uint))
    (let
        (
            (rental-id (var-get rental-nonce))
            (listing (unwrap! (map-get? listings listing-id) err-not-found))
            (total-cost (calculate-rental-cost (get daily-rate listing) duration))
            (renter-list (default-to (list) (map-get? renter-rentals tx-sender)))
        )
        (asserts! (is-eq (get status listing) status-available) err-not-available)
        (asserts! (>= duration (get min-duration listing)) err-invalid-parameters)
        (asserts! (<= duration (get max-duration listing)) err-invalid-parameters)
        
        (map-set rentals rental-id
            {
                listing-id: listing-id,
                renter: tx-sender,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height (* duration u144)),
                daily-rate: (get daily-rate listing),
                total-cost: total-cost,
                collateral-amount: (get collateral-required listing),
                status: rental-active,
                returned-at: none
            }
        )
        
        (map-set listings listing-id 
            (merge listing { 
                status: status-rented,
                total-rentals: (+ (get total-rentals listing) u1)
            })
        )
        
        (map-set active-rental-by-listing listing-id rental-id)
        (map-set renter-rentals tx-sender (unwrap-panic (as-max-len? (append renter-list rental-id) u20)))
        (var-set rental-nonce (+ rental-id u1))
        (ok { rental-id: rental-id, total-cost: total-cost, collateral: (get collateral-required listing) })
    )
)

(define-public (return-nft (rental-id uint))
    (let
        (
            (rental (unwrap! (map-get? rentals rental-id) err-not-found))
            (listing (unwrap! (map-get? listings (get listing-id rental)) err-not-found))
        )
        (asserts! (is-eq tx-sender (get renter rental)) err-not-renter)
        (asserts! (is-eq (get status rental) rental-active) err-not-found)
        
        (map-set rentals rental-id 
            (merge rental { status: rental-returned, returned-at: (some stacks-block-height) })
        )
        
        (map-set listings (get listing-id rental)
            (merge listing { 
                status: status-available,
                total-earned: (+ (get total-earned listing) (get total-cost rental))
            })
        )
        
        (map-delete active-rental-by-listing (get listing-id rental))
        (ok { collateral-returned: (get collateral-amount rental), rental-fee: (get total-cost rental) })
    )
)

(define-public (claim-default (rental-id uint))
    (let
        (
            (rental (unwrap! (map-get? rentals rental-id) err-not-found))
            (listing (unwrap! (map-get? listings (get listing-id rental)) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner listing)) err-owner-only)
        (asserts! (is-eq (get status rental) rental-active) err-not-found)
        (asserts! (> stacks-block-height (get end-block rental)) err-rental-active)
        
        (map-set rentals rental-id (merge rental { status: rental-defaulted }))
        (map-set listings (get listing-id rental) (merge listing { status: status-unlisted }))
        (map-delete active-rental-by-listing (get listing-id rental))
        (ok { collateral-claimed: (get collateral-amount rental) })
    )
)

(define-public (unlist-nft (listing-id uint))
    (let
        (
            (listing (unwrap! (map-get? listings listing-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner listing)) err-owner-only)
        (asserts! (is-eq (get status listing) status-available) err-rental-active)
        
        (map-set listings listing-id (merge listing { status: status-unlisted }))
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-listing-info (listing-id uint))
    (map-get? listings listing-id)
)

(define-read-only (get-rental-info (rental-id uint))
    (map-get? rentals rental-id)
)

(define-read-only (get-owner-listings (owner principal))
    (map-get? owner-listings owner)
)

(define-read-only (get-renter-rentals (renter principal))
    (map-get? renter-rentals renter)
)

(define-read-only (get-active-rental (listing-id uint))
    (map-get? active-rental-by-listing listing-id)
)

(define-read-only (get-rental-quote (listing-id uint) (duration uint))
    (match (map-get? listings listing-id)
        listing (ok {
            daily-rate: (get daily-rate listing),
            total-cost: (calculate-rental-cost (get daily-rate listing) duration),
            collateral: (get collateral-required listing),
            available: (is-eq (get status listing) status-available)
        })
        (err err-not-found)
    )
)

(define-read-only (is-rental-overdue (rental-id uint))
    (match (map-get? rentals rental-id)
        rental (ok (and 
            (is-eq (get status rental) rental-active)
            (> stacks-block-height (get end-block rental))
        ))
        (err err-not-found)
    )
)

(define-read-only (get-time-remaining (rental-id uint))
    (match (map-get? rentals rental-id)
        rental 
            (if (<= stacks-block-height (get end-block rental))
                (ok (- (get end-block rental) stacks-block-height))
                (ok u0)
            )
        (err err-not-found)
    )
)
