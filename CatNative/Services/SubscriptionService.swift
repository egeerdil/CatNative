//
//  SubscriptionService.swift
//  CatNative
//
//  Created by Ege Erdil on 13.10.2025.
//

import Foundation
import RevenueCat
import UIKit

class SubscriptionService: NSObject, ObservableObject {
    @Published var isPremiumActive = false
    @Published var premiumSource: PremiumSource = .none
    @Published var isLoading = false
    @Published var customerInfo: CustomerInfo?
    
    enum PremiumSource {
        case real
        case sandbox
        case none
    }
    
    private let supabaseService = SupabaseService.shared
    
    override init() {
        super.init()
        configureRevenueCat()
        setupAppStateNotifications()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupAppStateNotifications() {
        // Listen for app becoming active to refresh subscription status
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    @objc private func appDidBecomeActive() {
        print("📱 App became active - refreshing subscription status")
        Task {
            await forceRefreshCustomerInfo()
        }
    }
    
    private func configureRevenueCat() {
        // Configure RevenueCat with your API key
        // Replace with your actual RevenueCat API key
        Purchases.configure(withAPIKey: "appl_WHSBovdRppQZmbvXgyrUAuchaEv")
        
        // Set up delegate to listen for customer info updates
        Purchases.shared.delegate = self
        
        // Check initial subscription status
        Task {
            await checkSubscriptionStatus()
            // Force refresh customer info to ensure we have latest data
            await forceRefreshCustomerInfo()
        }
    }
    
    func checkSubscriptionStatus() async {
        await MainActor.run {
            isLoading = true
        }
        
        do {
            let customerInfo = try await Purchases.shared.customerInfo()
            
            await MainActor.run {
                self.customerInfo = customerInfo
                updatePremiumStatus(from: customerInfo)
                isLoading = false
            }
            
            print("✅ Subscription status checked: \(isPremiumActive ? "Premium" : "Free")")
            print("🐱 Premium source: \(premiumSource)")
            
        } catch {
            print("❌ Error checking subscription status: \(error)")
            await MainActor.run {
                isLoading = false
            }
        }
    }
    
    private func updatePremiumStatus(from customerInfo: CustomerInfo) {
        // Check multiple ways to determine premium status
        let hasPremiumEntitlement = customerInfo.entitlements.active["premium"] != nil
        
        // Also check for any active subscriptions (fallback)
        let hasActiveSubscriptions = !customerInfo.activeSubscriptions.isEmpty
        
        // Check for non-consumable purchases (lifetime purchases)
        let hasNonConsumablePurchases = !customerInfo.nonSubscriptions.isEmpty
        
        // Check if we're in sandbox environment (development/TestFlight)
        let isSandbox = customerInfo.originalPurchaseDate == nil || 
                       customerInfo.originalApplicationVersion == nil ||
                       ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" ||
                       ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] != nil
        
        // Determine premium status - be more lenient for TestFlight
        isPremiumActive = hasPremiumEntitlement || (hasActiveSubscriptions && isSandbox)
        
        // Determine premium source
        if hasPremiumEntitlement {
            if isSandbox {
                premiumSource = .sandbox
            } else {
                premiumSource = .real
            }
        } else if hasActiveSubscriptions && isSandbox {
            premiumSource = .sandbox
        } else {
            premiumSource = .none
        }
        
        // Log detailed information for debugging
        print("🔍 Subscription Debug Info:")
        print("   - Has Premium Entitlement: \(hasPremiumEntitlement)")
        print("   - Has Active Subscriptions: \(hasActiveSubscriptions)")
        print("   - Has Non-Consumable Purchases: \(hasNonConsumablePurchases)")
        print("   - Is Sandbox: \(isSandbox)")
        print("   - Premium Active: \(isPremiumActive)")
        print("   - Premium Source: \(premiumSource)")
        print("   - Active Entitlements: \(customerInfo.entitlements.active.keys)")
        print("   - All Entitlements: \(customerInfo.entitlements.all.keys)")
        print("   - Active Subscriptions: \(customerInfo.activeSubscriptions)")
        print("   - Non-Subscriptions: \(customerInfo.nonSubscriptions)")
        
        if let premiumEntitlement = customerInfo.entitlements.active["premium"] {
            print("   - Premium Entitlement Details:")
            print("     - Product Identifier: \(premiumEntitlement.productIdentifier)")
            print("     - Will Renew: \(premiumEntitlement.willRenew)")
            print("     - Period Type: \(premiumEntitlement.periodType)")
            print("     - Expiration Date: \(premiumEntitlement.expirationDate?.description ?? "No expiration")")
        }
        
        // Additional debug for TestFlight
        if isSandbox {
            print("   - TestFlight/Sandbox detected - using lenient premium detection")
        }
    }
    
    func purchaseSubscription(planId: String) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            // Get available offerings
            let offerings = try await Purchases.shared.offerings()
            
            guard let offering = offerings.current else {
                throw SubscriptionError.noOfferingsAvailable
            }
            
            // Find the package with the specified plan ID
            guard let package = offering.availablePackages.first(where: { $0.storeProduct.productIdentifier == planId }) else {
                throw SubscriptionError.packageNotFound
            }
            
            // Purchase the package
            let (_, customerInfo, _) = try await Purchases.shared.purchase(package: package)
            
            await MainActor.run {
                self.customerInfo = customerInfo
                updatePremiumStatus(from: customerInfo)
            }
            
            print("✅ Subscription purchased successfully: \(planId)")
            
            // Force refresh customer info to ensure latest status
            await forceRefreshCustomerInfo()
            
        } catch {
            print("❌ Error purchasing subscription: \(error)")
            throw error
        }
    }
    
    func restorePurchases() async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            let customerInfo = try await Purchases.shared.restorePurchases()
            
            await MainActor.run {
                self.customerInfo = customerInfo
                updatePremiumStatus(from: customerInfo)
            }
            
            print("✅ Purchases restored successfully")
            
        } catch {
            print("❌ Error restoring purchases: \(error)")
            throw error
        }
    }
    
    func getAvailableOfferings() async throws -> Offerings {
        return try await Purchases.shared.offerings()
    }
    
    func refreshSubscriptionStatus() async {
        print("🔄 Manually refreshing subscription status...")
        await checkSubscriptionStatus()
    }
    
    func forceRefreshCustomerInfo() async {
        do {
            print("🔄 Force refreshing customer info...")
            let customerInfo = try await Purchases.shared.customerInfo()
            
            await MainActor.run {
                self.customerInfo = customerInfo
                updatePremiumStatus(from: customerInfo)
            }
            
            print("✅ Customer info refreshed successfully")
        } catch {
            print("❌ Error refreshing customer info: \(error)")
        }
    }
}

// MARK: - PurchasesDelegate
extension SubscriptionService: PurchasesDelegate {
    func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor in
            self.customerInfo = customerInfo
            updatePremiumStatus(from: customerInfo)
        }
    }
}

// MARK: - Error Types
enum SubscriptionError: Error, LocalizedError {
    case noOfferingsAvailable
    case packageNotFound
    case purchaseFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .noOfferingsAvailable:
            return "No subscription offerings available"
        case .packageNotFound:
            return "Subscription package not found"
        case .purchaseFailed(let message):
            return "Purchase failed: \(message)"
        }
    }
}
