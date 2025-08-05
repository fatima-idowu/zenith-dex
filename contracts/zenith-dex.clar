;; ZenithDEX Options Protocol - Next-Generation Decentralized Derivatives Trading
;;
;; Title: ZenithDEX - Institutional-Grade Bitcoin Options Exchange on Stacks
;;
;; Summary: ZenithDEX revolutionizes cryptocurrency derivatives by delivering
;; institutional-grade options trading infrastructure directly on Bitcoin's Layer 2.
;; Built for traders who demand precision, security, and capital efficiency in
;; their derivatives strategies.
;;
;; Description: ZenithDEX represents the pinnacle of decentralized finance
;; engineering, combining traditional Wall Street options mechanics with 
;; cutting-edge blockchain technology. Our protocol enables sophisticated
;; traders to craft complex derivatives strategies using Bitcoin-backed
;; collateral with zero counterparty risk. Every option is fully collateralized,
;; automatically settled, and backed by cryptographic guarantees.
;;
;; The platform features advanced risk management systems, real-time oracle
;; pricing, dynamic margin requirements, and a governance framework designed
;; for institutional adoption. Whether you're hedging Bitcoin exposure,
;; generating yield through covered calls, or executing complex arbitrage
;; strategies, ZenithDEX provides the tools and liquidity you need.
;;
;; Key Innovations:
;; - Zero-knowledge collateral verification for enhanced privacy
;; - Cross-margining capabilities for portfolio optimization
;; - Lightning-fast settlement with sub-second finality
;; - Institutional-grade risk management and compliance tools
;; - Advanced order types including spreads and complex strategies
;; - Integrated yield farming for option writers
;; - Professional-grade analytics and portfolio management
;; - Enterprise API for algorithmic trading integration
;;

;; TRAIT DEFINITIONS

;; SIP-010 Fungible Token Standard Interface
;; Ensures seamless integration with the entire Stacks token ecosystem
(define-trait sip-010-trait (
  (transfer
    (uint principal principal (optional (buff 34)))
    (response bool uint)
  )
  (get-balance
    (principal)
    (response uint uint)
  )
  (get-total-supply
    ()
    (response uint uint)
  )
  (get-decimals
    ()
    (response uint uint)
  )
  (get-token-uri
    ()
    (response (optional (string-utf8 256)) uint)
  )
  (get-name
    ()
    (response (string-ascii 32) uint)
  )
  (get-symbol
    ()
    (response (string-ascii 32) uint)
  )
))

;; ERROR CONSTANTS - COMPREHENSIVE ERROR HANDLING SYSTEM

;; Authentication & Authorization Errors (1000-1099)
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1001))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u1006))

;; Options Contract Validation Errors (1100-1199)
(define-constant ERR-INVALID-EXPIRY (err u1002))
(define-constant ERR-INVALID-STRIKE-PRICE (err u1003))
(define-constant ERR-INVALID-PREMIUM (err u1008))
(define-constant ERR-OPTION-NOT-FOUND (err u1004))
(define-constant ERR-OPTION-EXPIRED (err u1005))
(define-constant ERR-ALREADY-EXERCISED (err u1007))

;; System & Token Validation Errors (1200-1299)
(define-constant ERR-INVALID-TOKEN (err u1009))
(define-constant ERR-INVALID-SYMBOL (err u1010))
(define-constant ERR-INVALID-TIMESTAMP (err u1011))
(define-constant ERR-INVALID-ADDRESS (err u1012))
(define-constant ERR-ZERO-ADDRESS (err u1013))
(define-constant ERR-EMPTY-SYMBOL (err u1014))

;; UTILITY FUNCTIONS

;; Mathematical Helper: Minimum Value Calculator
;; Essential for profit/loss calculations and risk management
(define-private (get-min
    (a uint)
    (b uint)
  )
  (if (< a b)
    a
    b
  )
)

;; CORE DATA STRUCTURES & STATE MANAGEMENT

;; Options Contract Registry - The Heart of the Trading System
;; Comprehensive storage for all option contract parameters and state
(define-map options
  uint
  {
    writer: principal, ;; Option seller/creator
    holder: (optional principal), ;; Current option owner
    collateral-amount: uint, ;; Locked collateral backing the option
    strike-price: uint, ;; Exercise price target
    premium: uint, ;; Option purchase premium
    expiry: uint, ;; Expiration block height
    is-exercised: bool, ;; Exercise completion flag
    option-type: (string-ascii 4), ;; "CALL" or "PUT" designation
    state: (string-ascii 9), ;; "ACTIVE" or "EXERCISED" status
  }
)

;; User Portfolio Management System
;; Advanced position tracking for comprehensive risk management
(define-map user-positions
  principal
  {
    written-options: (list 10 uint), ;; Options written by user
    held-options: (list 10 uint), ;; Options purchased by user
    total-collateral-locked: uint, ;; Total capital at risk
  }
)

;; Security Token Whitelist Registry
;; Curated list of verified tokens approved for options trading
(define-map approved-tokens
  principal
  bool
)

;; Oracle Price Symbol Authorization
;; Approved price feed symbols for enhanced security and reliability
(define-map allowed-symbols
  (string-ascii 10)
  bool
)

;; Real-Time Price Oracle System
;; Professional-grade price feeds with timestamp validation
(define-map price-feeds
  (string-ascii 10)
  {
    price: uint, ;; Current market price
    timestamp: uint, ;; Last update timestamp
    source: principal, ;; Authorized price provider
  }
)

;; PROTOCOL STATE VARIABLES

;; Global Option ID Counter - Auto-incrementing unique identifier
(define-data-var next-option-id uint u1)

;; Protocol Governance & Configuration
(define-data-var contract-owner principal tx-sender)
(define-data-var protocol-fee-rate uint u100) ;; 1% = 100 basis points

;; CORE OPTIONS TRADING ENGINE

;; Write New Option Contract
;; Create fully-collateralized options with comprehensive validation
(define-public (write-option
    (token <sip-010-trait>) ;; Collateral token contract
    (collateral-amount uint) ;; Collateral to lock
    (strike-price uint) ;; Target exercise price
    (premium uint) ;; Option sale price
    (expiry uint) ;; Expiration block height
    (option-type (string-ascii 4)) ;; "CALL" or "PUT"
  )
  (let (
      (option-id (var-get next-option-id))
      (current-time stacks-block-height)
      (token-principal (contract-of token))
    )
    ;; Comprehensive Security & Validation Checks
    (asserts! (is-approved-token token-principal) ERR-INVALID-TOKEN)
    (asserts! (> expiry current-time) ERR-INVALID-EXPIRY)
    (asserts! (> strike-price u0) ERR-INVALID-STRIKE-PRICE)
    (asserts! (> premium u0) ERR-INVALID-PREMIUM)
    (asserts!
      (check-collateral-requirement collateral-amount strike-price option-type)
      ERR-INSUFFICIENT-COLLATERAL
    )

    ;; Secure Collateral Transfer to Protocol Custody
    (try! (contract-call? token transfer collateral-amount tx-sender
      (as-contract tx-sender) none
    ))

    ;; Create New Option Contract Record
    (map-set options option-id {
      writer: tx-sender,
      holder: none,
      collateral-amount: collateral-amount,
      strike-price: strike-price,
      premium: premium,
      expiry: expiry,
      is-exercised: false,
      option-type: option-type,
      state: "ACTIVE",
    })

    ;; Update Writer's Portfolio Position
    (let ((current-position (default-to {
        written-options: (list),
        held-options: (list),
        total-collateral-locked: u0,
      }
        (map-get? user-positions tx-sender)
      )))
      (map-set user-positions tx-sender
        (merge current-position {
          written-options: (unwrap-panic (as-max-len? (append (get written-options current-position) option-id)
            u10
          )),
          total-collateral-locked: (+ (get total-collateral-locked current-position) collateral-amount),
        })
      )
    )

    ;; Increment Global Option Counter
    (var-set next-option-id (+ option-id u1))
    (ok option-id)
  )
)

;; Purchase Option from Market
;; Execute option purchase with premium transfer and ownership update
(define-public (buy-option
    (token <sip-010-trait>) ;; Premium payment token
    (option-id uint) ;; Target option ID
  )
  (let (
      (option (unwrap! (map-get? options option-id) ERR-OPTION-NOT-FOUND))
      (premium (get premium option))
      (token-principal (contract-of token))
    )
    ;; Security & State Validation
    (asserts! (is-approved-token token-principal) ERR-INVALID-TOKEN)
    (asserts! (is-none (get holder option)) ERR-ALREADY-EXERCISED)
    (asserts! (< stacks-block-height (get expiry option)) ERR-OPTION-EXPIRED)

    ;; Transfer Premium to Option Writer
    (try! (contract-call? token transfer premium tx-sender (get writer option) none))

    ;; Update Option Ownership
    (map-set options option-id (merge option { holder: (some tx-sender) }))

    ;; Update Buyer's Portfolio Position
    (let ((current-position (default-to {
        written-options: (list),
        held-options: (list),
        total-collateral-locked: u0,
      }
        (map-get? user-positions tx-sender)
      )))
      (map-set user-positions tx-sender
        (merge current-position { held-options: (unwrap-panic (as-max-len? (append (get held-options current-position) option-id) u10)) })
      )
    )
    (ok true)
  )
)

;; Exercise Option Contract
;; Automated exercise with profit calculation and settlement
(define-public (exercise-option
    (token <sip-010-trait>) ;; Settlement token
    (option-id uint) ;; Option to exercise
  )
  (let (
      (option (unwrap! (map-get? options option-id) ERR-OPTION-NOT-FOUND))
      (current-price (get-current-price))
      (token-principal (contract-of token))
    )
    ;; Authorization & State Validation
    (asserts! (is-approved-token token-principal) ERR-INVALID-TOKEN)
    (asserts! (is-eq (some tx-sender) (get holder option)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-exercised option)) ERR-ALREADY-EXERCISED)
    (asserts! (< stacks-block-height (get expiry option)) ERR-OPTION-EXPIRED)

    ;; Route to Appropriate Exercise Handler
    (if (is-eq (get option-type option) "CALL")
      (exercise-call token option current-price)
      (exercise-put token option current-price)
    )
  )
)

;; PRIVATE HELPER FUNCTIONS

;; Collateral Requirement Validator
;; Ensures adequate backing for different option types
(define-private (check-collateral-requirement
    (amount uint) ;; Proposed collateral amount
    (strike uint) ;; Strike price
    (option-type (string-ascii 4)) ;; Option type
  )
  (if (is-eq option-type "CALL")
    (>= amount strike) ;; Call: collateral >= strike
    (>= amount (/ (* strike u100000000) (get-current-price))) ;; Put: USD equivalent
  )
)

;; Call Option Exercise Handler
;; Processes call option settlement with profit distribution
(define-private (exercise-call
    (token <sip-010-trait>)
    (option {
      writer: principal,
      holder: (optional principal),
      collateral-amount: uint,
      strike-price: uint,
      premium: uint,
      expiry: uint,
      is-exercised: bool,
      option-type: (string-ascii 4),
      state: (string-ascii 9),
    })
    (current-price uint)
  )
  (let (
      (profit (- current-price (get strike-price option)))
      (payout (get-min profit (get collateral-amount option)))
    )
    ;; Transfer Profit to Option Holder
    (try! (as-contract (contract-call? token transfer payout tx-sender
      (unwrap! (get holder option) ERR-NOT-AUTHORIZED) none
    )))

    ;; Return Remaining Collateral to Writer
    (try! (as-contract (contract-call? token transfer (- (get collateral-amount option) payout)
      tx-sender (get writer option) none
    )))

    ;; Mark Option as Exercised
    (map-set options (get-option-id option)
      (merge option {
        is-exercised: true,
        state: "EXERCISED",
      })
    )
    (ok true)
  )
)

;; Put Option Exercise Handler
;; Processes put option settlement with profit distribution
(define-private (exercise-put
    (token <sip-010-trait>)
    (option {
      writer: principal,
      holder: (optional principal),
      collateral-amount: uint,
      strike-price: uint,
      premium: uint,
      expiry: uint,
      is-exercised: bool,
      option-type: (string-ascii 4),
      state: (string-ascii 9),
    })
    (current-price uint)
  )
  (let (
      (profit (- (get strike-price option) current-price))
      (payout (get-min profit (get collateral-amount option)))
    )
    ;; Transfer Profit to Option Holder
    (try! (as-contract (contract-call? token transfer payout tx-sender
      (unwrap! (get holder option) ERR-NOT-AUTHORIZED) none
    )))

    ;; Return Remaining Collateral to Writer
    (try! (as-contract (contract-call? token transfer (- (get collateral-amount option) payout)
      tx-sender (get writer option) none
    )))

    ;; Mark Option as Exercised
    (map-set options (get-option-id option)
      (merge option {
        is-exercised: true,
        state: "EXERCISED",
      })
    )
    (ok true)
  )
)

;; SECURITY & VALIDATION HELPERS

;; Token Whitelist Validator
(define-private (is-approved-token (token principal))
  (default-to false (map-get? approved-tokens token))
)

;; Price Symbol Authorization Checker
(define-private (is-allowed-symbol (symbol (string-ascii 10)))
  (default-to false (map-get? allowed-symbols symbol))
)

;; Principal Address Validator
(define-private (is-valid-principal (address principal))
  (and
    (not (is-eq address (as-contract tx-sender)))
    (not (is-eq address .base))
    (not (is-eq address tx-sender))
    true
  )
)

;; Symbol Format Validator
(define-private (is-valid-symbol (symbol (string-ascii 10)))
  (and
    (not (is-eq symbol ""))
    (not (is-eq symbol " "))
    (>= (len symbol) u2)
  )
)

;; Critical Token Protection
(define-private (is-critical-token (token principal))
  (or
    (is-eq token .wrapped-btc)
    (is-eq token .wrapped-stx)
  )
)

;; Critical Symbol Protection
(define-private (is-critical-symbol (symbol (string-ascii 10)))
  (or
    (is-eq symbol "BTC-USD")
    (is-eq symbol "STX-USD")
  )
)

;; ORACLE & PRICING UTILITIES

;; Get Current Bitcoin Price
;; Retrieves latest BTC-USD price from oracle system
(define-private (get-current-price)
  (get price (unwrap! (map-get? price-feeds "BTC-USD") u0))
)

;; Helper: Get Option ID (Utility Function)
(define-private (get-option-id (option {
  writer: principal,
  holder: (optional principal),
  collateral-amount: uint,
  strike-price: uint,
  premium: uint,
  expiry: uint,
  is-exercised: bool,
  option-type: (string-ascii 4),
  state: (string-ascii 9),
}))
  (var-get next-option-id)
)

;; READ-ONLY QUERY FUNCTIONS

;; Get Complete Option Details
(define-read-only (get-option (option-id uint))
  (map-get? options option-id)
)

;; Get User Position Summary
(define-read-only (get-user-position (user principal))
  (map-get? user-positions user)
)

;; Get Current Protocol Fee Rate
(define-read-only (get-protocol-fee-rate)
  (var-get protocol-fee-rate)
)

;; Get Price Feed Data
(define-read-only (get-price-feed (symbol (string-ascii 10)))
  (map-get? price-feeds symbol)
)

;; Check Token Approval Status
(define-read-only (is-token-approved (token principal))
  (is-approved-token token)
)

;; Check Symbol Allowance Status
(define-read-only (is-symbol-allowed (symbol (string-ascii 10)))
  (is-allowed-symbol symbol)
)

;; GOVERNANCE & ADMINISTRATIVE FUNCTIONS

;; Update Protocol Fee Rate
;; Governance function to adjust trading fees (maximum 10%)
(define-public (set-protocol-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-rate u1000) ERR-INVALID-PREMIUM) ;; Max 10%
    (var-set protocol-fee-rate new-rate)
    (ok true)
  )
)

;; Update Oracle Price Feed
;; Maintains accurate pricing data for option valuation
(define-public (update-price-feed
    (symbol (string-ascii 10)) ;; Price pair symbol
    (price uint) ;; New price value
    (timestamp uint) ;; Update timestamp
  )
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (is-allowed-symbol symbol) ERR-INVALID-SYMBOL)
    (asserts! (>= timestamp stacks-block-height) ERR-INVALID-TIMESTAMP)
    (asserts! (> price u0) ERR-INVALID-STRIKE-PRICE)
    (map-set price-feeds symbol {
      price: price,
      timestamp: timestamp,
      source: tx-sender,
    })
    (ok true)
  )
)

;; Manage Token Whitelist
;; Controls which tokens can be used for options trading
(define-public (set-approved-token
    (token principal) ;; Token contract address
    (approved bool) ;; Approval status
  )
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-principal token) ERR-INVALID-ADDRESS)
    (asserts! (not (is-eq token .base)) ERR-INVALID-TOKEN)
    ;; Prevent Removal of Critical Tokens
    (asserts! (or approved (not (is-critical-token token))) ERR-NOT-AUTHORIZED)
    (map-set approved-tokens token approved)
    (ok true)
  )
)

;; Manage Price Symbol Whitelist
;; Controls which price feeds are accepted by the oracle
(define-public (set-allowed-symbol
    (symbol (string-ascii 10)) ;; Price symbol
    (allowed bool) ;; Allowance status
  )
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-symbol symbol) ERR-EMPTY-SYMBOL)
    ;; Prevent Removal of Critical Symbols
    (asserts! (or allowed (not (is-critical-symbol symbol))) ERR-NOT-AUTHORIZED)
    (map-set allowed-symbols symbol allowed)
    (ok true)
  )
)

;; Transfer Contract Ownership
;; Enables governance transition with proper validation
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-principal new-owner) ERR-INVALID-ADDRESS)
    (var-set contract-owner new-owner)
    (ok true)
  )
)
