# Lend Loop

A Clarity smart contract for peer-to-peer NFT rentals with collateral protection, flexible duration, and automated return tracking.

## Overview

Lend Loop enables NFT owners to monetize their assets by renting them out, while renters gain temporary access to valuable NFTs for gaming, events, or utility purposes. The collateral system ensures owner protection, and time-based tracking enables automated default handling.

## Features

- **Peer-to-Peer Rentals**: Direct NFT lending between users
- **Collateral Protection**: Renters deposit collateral to secure the NFT
- **Flexible Duration**: Configurable min/max rental periods
- **Daily Rate Pricing**: Simple per-day rental costs
- **Automated Tracking**: Block-based rental period monitoring
- **Default Handling**: Owners claim collateral on non-return
- **Rental History**: Track total rentals and earnings per listing
- **Multi-NFT Support**: List and manage multiple NFTs

## Use Cases

- **Gaming NFTs**: Rent powerful in-game items or characters
- **Virtual Land**: Temporary access to metaverse properties
- **Event Access**: Borrow membership NFTs for exclusive events
- **PFP Collections**: Try before you buy on profile pictures
- **Utility NFTs**: Access subscription-based NFT benefits
- **Art Display**: Rent digital art for virtual galleries
- **Domain Names**: Temporary use of valuable ENS/BNS names
- **Music NFTs**: Access royalty-sharing NFTs temporarily

## How NFT Rental Works

**Traditional NFT Ownership:**
```
Buy NFT → Own forever OR Sell completely
Problem: High barrier, no temporary access
```

**NFT Rental Model:**
```
1. Owner lists NFT with terms
2. Renter pays rental fee + collateral
3. Renter uses NFT for duration
4. Renter returns NFT → Gets collateral back
   OR Renter defaults → Owner keeps collateral
```

### Example Scenario

**Gaming Guild Rental:**
```
NFT: Legendary Sword (worth 1000 tokens)
Daily Rate: 5 tokens
Collateral: 1200 tokens (120% of value)
Duration: 7 days

Renter pays: 35 tokens (rental) + 1200 tokens (collateral)
Renter uses sword for 7 days
Renter returns → Gets 1200 collateral back
Owner earns: 35 tokens passive income
```

## Contract Functions

### Public Functions

#### `list-nft`
List an NFT for rental with terms and pricing.

**Parameters:**
- `nft-contract` (principal): NFT contract address
- `token-id` (uint): Specific token ID
- `daily-rate` (uint): Rental cost per day
- `collateral-required` (uint): Security deposit amount
- `min-duration` (uint): Minimum rental days
- `max-duration` (uint): Maximum rental days

**Returns:** Listing ID (uint)

**Example:**
```clarity
;; List a gaming NFT for rent
(contract-call? .lend-loop list-nft
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7.game-items  ;; NFT contract
    u42                    ;; Token ID (Legendary Sword)
    u5000000               ;; 5 tokens/day
    u1200000000            ;; 1200 tokens collateral
    u1                     ;; Min 1 day
    u30                    ;; Max 30 days
)
;; Returns: (ok u0)  <- Listing ID
```

#### `rent-nft`
Rent an available NFT for a specified duration.

**Parameters:**
- `listing-id` (uint): NFT listing to rent
- `duration` (uint): Rental period in days

**Returns:** Rental details (rental-id, total-cost, collateral)

**Restrictions:** NFT must be available, duration within limits

**Example:**
```clarity
;; Rent the Legendary Sword for 7 days
(contract-call? .lend-loop rent-nft u0 u7)
;; Returns: (ok { 
;;   rental-id: u0, 
;;   total-cost: u35000000,      <- 35 tokens (5 × 7)
;;   collateral: u1200000000     <- 1200 tokens deposit
;; })
```

#### `return-nft`
Return a rented NFT and reclaim collateral.

**Parameters:**
- `rental-id` (uint): Active rental to return

**Returns:** Return details (collateral-returned, rental-fee)

**Restrictions:** Only renter can return, rental must be active

**Example:**
```clarity
;; Return the sword after using it
(contract-call? .lend-loop return-nft u0)
;; Returns: (ok { 
;;   collateral-returned: u1200000000,  <- Full collateral back
;;   rental-fee: u35000000              <- Fee paid to owner
;; })
```

#### `claim-default`
Owner claims collateral when renter doesn't return NFT.

**Parameters:**
- `rental-id` (uint): Overdue rental

**Returns:** Collateral claimed amount

**Restrictions:** Only owner, rental must be expired and active

**Example:**
```clarity
;; Renter didn't return - claim collateral after expiry
(contract-call? .lend-loop claim-default u0)
;; Returns: (ok { collateral-claimed: u1200000000 })
;; Owner receives 1200 tokens as compensation
;; NFT listing marked as unlisted
```

#### `unlist-nft`
Remove an NFT from rental marketplace.

**Parameters:**
- `listing-id` (uint): Listing to remove

**Returns:** Success boolean

**Restrictions:** Only owner, NFT must not be currently rented

**Example:**
```clarity
;; Remove listing when no longer want to rent out
(contract-call? .lend-loop unlist-nft u0)
;; Returns: (ok true)
```

### Read-Only Functions

#### `get-listing-info`
Retrieves complete listing details.

**Parameters:**
- `listing-id` (uint)

**Returns:** Listing object
```clarity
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
```

#### `get-rental-info`
Retrieves rental details and status.

**Parameters:**
- `rental-id` (uint)

**Returns:** Rental object
```clarity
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
```

#### `get-owner-listings`
Lists all NFTs listed by an owner.

**Parameters:**
- `owner` (principal)

**Returns:** List of listing IDs (up to 30)

#### `get-renter-rentals`
Lists all rentals by a renter.

**Parameters:**
- `renter` (principal)

**Returns:** List of rental IDs (up to 20)

#### `get-active-rental`
Gets the current active rental for a listing.

**Parameters:**
- `listing-id` (uint)

**Returns:** Active rental ID (if exists)

#### `get-rental-quote`
Calculate rental cost before committing.

**Parameters:**
- `listing-id` (uint)
- `duration` (uint): Desired rental days

**Returns:** Quote details
```clarity
{
    daily-rate: uint,
    total-cost: uint,
    collateral: uint,
    available: bool
}
```

**Example:**
```clarity
;; Get quote for 14-day rental
(contract-call? .lend-loop get-rental-quote u0 u14)
;; Returns: (ok {
;;   daily-rate: u5000000,
;;   total-cost: u70000000,      <- 70 tokens
;;   collateral: u1200000000,    <- 1200 tokens
;;   available: true
;; })
```

#### `is-rental-overdue`
Check if a rental has passed its return deadline.

**Parameters:**
- `rental-id` (uint)

**Returns:** Boolean (true if overdue)

**Example:**
```clarity
(contract-call? .lend-loop is-rental-overdue u0)
;; Returns: (ok true)  <- Renter should have returned by now!
```

#### `get-time-remaining`
Shows blocks remaining until rental expires.

**Parameters:**
- `rental-id` (uint)

**Returns:** Blocks remaining (0 if expired)

**Example:**
```clarity
(contract-call? .lend-loop get-time-remaining u0)
;; Returns: (ok u720)  <- ~5 days remaining (720 blocks ÷ 144/day)
```

## Listing Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | AVAILABLE | NFT ready to be rented |
| u2 | RENTED | Currently being rented |
| u3 | UNLISTED | Removed from marketplace |

## Rental Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | ACTIVE | Rental in progress |
| u2 | RETURNED | NFT returned, collateral released |
| u3 | DEFAULTED | Renter didn't return, collateral claimed |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1000 | err-owner-only | Only listing owner can perform action |
| u1001 | err-not-found | Listing or rental not found |
| u1002 | err-already-listed | NFT already listed |
| u1003 | err-not-available | NFT not available for rent |
| u1004 | err-already-rented | NFT currently being rented |
| u1005 | err-not-renter | Only renter can perform action |
| u1006 | err-rental-active | Cannot modify during active rental |
| u1007 | err-rental-expired | Rental period has ended |
| u1008 | err-insufficient-collateral | Collateral amount too low |
| u1009 | err-invalid-parameters | Invalid input parameters |

## Time Calculations

The contract uses block heights for time tracking:
- **1 day ≈ 144 blocks** (assuming ~10 minute blocks)
- Duration in function calls is in **days**
- End block = Start block + (Duration × 144)

**Examples:**
```
1 day rental → 144 blocks
7 day rental → 1,008 blocks
30 day rental → 4,320 blocks
```

## Complete Workflow Examples

### NFT Owner Journey

```clarity
;; === ALICE LISTS HER GAMING NFT ===

;; 1. Alice lists her rare sword for rental
(contract-call? .lend-loop list-nft
    'SP2J6ZY...game-items   ;; NFT contract
    u42                     ;; Token ID
    u10000000               ;; 10 tokens/day
    u500000000              ;; 500 tokens collateral
    u3                      ;; Min 3 days
    u14                     ;; Max 14 days
)
;; Returns: (ok u0)

;; 2. Check listing is live
(contract-call? .lend-loop get-listing-info u0)
;; Shows: status: u1 (AVAILABLE), total-rentals: u0

;; 3. Bob rents it for 7 days
;; ... Bob pays 70 tokens rental + 500 collateral ...

;; 4. Alice checks status
(contract-call? .lend-loop get-listing-info u0)
;; Shows: status: u2 (RENTED), total-rentals: u1

;; 5. Bob returns after 5 days (early return allowed)
;; Alice's NFT is back, she earned 70 tokens

;; 6. Check earnings
(contract-call? .lend-loop get-listing-info u0)
;; Shows: status: u1 (AVAILABLE), total-earned: u70000000

;; 7. Charlie rents for 10 days
;; Alice earns another 100 tokens

;; 8. After multiple rentals
(contract-call? .lend-loop get-listing-info u0)
;; Shows: total-rentals: u8, total-earned: u620000000
;; Alice earned 620 tokens in passive income!
```

### NFT Renter Journey

```clarity
;; === BOB RENTS AN NFT ===

;; 1. Bob finds a listing he wants
(contract-call? .lend-loop get-listing-info u0)
;; Shows sword with 10 tokens/day, 500 collateral

;; 2. Get quote for 7 days
(contract-call? .lend-loop get-rental-quote u0 u7)
;; Returns: { total-cost: u70000000, collateral: u500000000, available: true }

;; 3. Rent the NFT
(contract-call? .lend-loop rent-nft u0 u7)
;; Returns: (ok { rental-id: u0, total-cost: u70000000, collateral: u500000000 })
;; Bob pays 570 tokens total (70 rental + 500 collateral)

;; 4. Check rental details
(contract-call? .lend-loop get-rental-info u0)
;; Shows: start-block, end-block, status: u1 (ACTIVE)

;; 5. Bob uses the sword in-game for raids...

;; 6. Check time remaining
(contract-call? .lend-loop get-time-remaining u0)
;; Returns: (ok u288)  <- 2 days left

;; 7. Bob finishes early, returns NFT
(contract-call? .lend-loop return-nft u0)
;; Returns: (ok { collateral-returned: u500000000, rental-fee: u70000000 })
;; Bob gets 500 tokens collateral back!

;; 8. View rental history
(contract-call? .lend-loop get-renter-rentals tx-sender)
;; Returns: [u0]  <- All Bob's past rentals
```

### Default Scenario

```clarity
;; === HANDLING NON-RETURN ===

;; 1. Charlie rents Alice's NFT for 7 days
(contract-call? .lend-loop rent-nft u0 u7)
;; Charlie pays 70 tokens + 500 collateral

;; 2. 7 days pass... Charlie doesn't return

;; 3. Check if overdue
(contract-call? .lend-loop is-rental-overdue u0)
;; Returns: (ok true)  <- Rental expired!

;; 4. Check time remaining
(contract-call? .lend-loop get-time-remaining u0)
;; Returns: (ok u0)  <- No time left

;; 5. Alice claims the collateral
(contract-call? .lend-loop claim-default u0)
;; Returns: (ok { collateral-claimed: u500000000 })
;; Alice receives 500 tokens!

;; 6. Check rental status
(contract-call? .lend-loop get-rental-info u0)
;; Shows: status: u3 (DEFAULTED)

;; 7. Check listing status
(contract-call? .lend-loop get-listing-info u0)
;; Shows: status: u3 (UNLISTED)
;; NFT essentially "sold" to Charlie via collateral
```

### Managing Multiple Listings

```clarity
;; === PORTFOLIO MANAGEMENT ===

;; 1. Alice lists multiple NFTs
(contract-call? .lend-loop list-nft 'SP...game u42 u10000000 u500000000 u1 u30)  ;; Sword
(contract-call? .lend-loop list-nft 'SP...game u99 u5000000 u300000000 u1 u14)   ;; Shield
(contract-call? .lend-loop list-nft 'SP...land u7 u50000000 u2000000000 u7 u90)  ;; Virtual Land

;; 2. View all Alice's listings
(contract-call? .lend-loop get-owner-listings 'SP2J6ZY...)
;; Returns: [u0, u1, u2]  <- 3 listings

;; 3. Check each listing's performance
(contract-call? .lend-loop get-listing-info u0)  ;; Sword: 15 rentals, 950 tokens earned
(contract-call? .lend-loop get-listing-info u1)  ;; Shield: 8 rentals, 280 tokens earned
(contract-call? .lend-loop get-listing-info u2)  ;; Land: 3 rentals, 4500 tokens earned

;; 4. Unlist underperforming asset
(contract-call? .lend-loop unlist-nft u1)
;; Shield removed from marketplace
```

## Collateral Strategy Guide

### For NFT Owners

**Setting Collateral Amount:**
```
Conservative: 100-120% of NFT floor price
Standard: 80-100% of NFT floor price
Risky: 50-80% of NFT floor price
```

**Example Calculations:**
```
NFT Worth: 1000 tokens

Conservative (120%): 1200 token collateral
- Full protection even if floor drops
- Might reduce rental demand

Standard (100%): 1000 token collateral
- Balanced protection
- Fair for most rentals

Risky (80%): 800 token collateral
- Lower barrier for renters
- Some loss risk if default
```

### For Renters

**Budget Calculation:**
```
Total Needed = Rental Fee + Collateral
Rental Fee = Daily Rate × Duration
```

**Example:**
```
Daily Rate: 10 tokens
Duration: 7 days
Collateral: 500 tokens

Rental Fee: 10 × 7 = 70 tokens
Total Upfront: 70 + 500 = 570 tokens
After Return: Get 500 back
Net Cost: 70 tokens
```

## Real-World Applications

### Gaming Guild Operations
```
Guild owns: 50 legendary items
Daily rentals: 30 items rented
Average rate: 10 tokens/day
Monthly income: 9,000 tokens passive income
```

### Virtual Land Investment
```
Land value: 10,000 tokens
Daily rate: 100 tokens (1% daily)
Collateral: 12,000 tokens
Monthly income: 3,000 tokens if consistently rented
Annual ROI: 36% from rentals alone
```

### Event Access Rental
```
VIP NFT value: 500 tokens
Event duration: 1 day
Daily rate: 50 tokens (10% for one-time use)
Renter saves: 450 tokens vs buying
Owner earns: 50 tokens for unused NFT
```

## Advantages Over Selling

✅ **Passive Income**: Earn repeatedly from same NFT  
✅ **Retain Ownership**: Keep long-term asset appreciation  
✅ **Collateral Security**: Protected against loss  
✅ **Market Flexibility**: Adjust rates based on demand  
✅ **Community Access**: Let others experience your NFTs  
✅ **No Platform Fees**: Peer-to-peer transactions  

## Security Considerations

- **Collateral Lock**: Renters must deposit before receiving NFT
- **Time Enforcement**: Rentals tracked by block height
- **Owner Protection**: Collateral covers default scenarios
- **Single Active Rental**: One renter per listing at a time
- **Status Validation**: Actions only allowed in appropriate states
- **Authorization Checks**: Only relevant parties can act
- **History Tracking**: All rentals permanently recorded

## Limitations

- **No Partial Refunds**: Full rental fee regardless of early return
- **Fixed Collateral**: Cannot adjust during active rental
- **Manual Default**: Owner must claim, not automatic
- **No Extensions**: Cannot extend rental duration mid-rental
- **Single Collateral Type**: Only tracks amounts, not actual tokens
- **No Rating System**: No renter/owner reputation tracking

## Future Enhancements

- **Escrow Integration**: Hold actual tokens in contract
- **Automatic Defaults**: Time-triggered collateral release
- **Rental Extensions**: Extend duration mid-rental
- **Partial Refunds**: Pro-rata refund for early returns
- **Rating System**: Reputation for renters and owners
- **Bundle Rentals**: Rent multiple NFTs together
- **Subscription Model**: Monthly access passes
- **Revenue Sharing**: Split rental income with others
- **Insurance Pool**: Community protection against defaults
- **Dynamic Pricing**: Demand-based rate adjustments

## Integration Example

```clarity
;; Building a rental marketplace dashboard

(define-read-only (get-listing-summary (listing-id uint))
    (let
        (
            (listing (unwrap! (contract-call? .lend-loop get-listing-info listing-id) err-not-found))
            (active-rental (contract-call? .lend-loop get-active-rental listing-id))
        )
        (ok {
            listing: listing,
            is-available: (is-eq (get status listing) u1),
            current-rental: active-rental,
            roi-percentage: (if (> (get total-earned listing) u0)
                              (/ (* (get total-earned listing) u100) (get collateral-required listing))
                              u0)
        })
    )
)
```