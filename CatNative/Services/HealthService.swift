//
//  HealthService.swift
//  CatNative
//
//  Created by Ege Erdil on 13.10.2025.
//

import Foundation
import Combine

final class HealthService: ObservableObject {
    @Published var healthData: [HealthData] = []
    @Published var reminders: [CatReminder] = []
    @Published var error: String?
    @Published var isLoading = false
    
    private let catService: CatService
    private let supabaseService = SupabaseService.shared
    private var cancellables: Set<AnyCancellable> = []
    
    init(catService: CatService) {
        self.catService = catService
    }
    
    // MARK: - Health Data Methods
    
    func fetchHealthData(for catId: UUID) async {
        guard let selectedCat = catService.selectedCat,
              let databaseId = selectedCat.databaseId else {
            await MainActor.run {
                self.error = "No cat selected or cat not synced with database"
            }
            return
        }
        
        await MainActor.run {
            self.isLoading = true
            self.error = nil
        }
        
        do {
            let fetchedData = try await supabaseService.fetchHealthData(for: databaseId)
            
            // Update the catId for each health data entry
            let updatedData = fetchedData.map { data in
                HealthData(
                    id: data.id,
                    catId: catId,
                    userId: data.userId,
                    catDatabaseId: data.catDatabaseId,
                    food: data.food,
                    toilet: data.toilet,
                    weight: data.weight,
                    mood: data.mood,
                    urinationFrequency: data.urinationFrequency,
                    urineVolumeColor: data.urineVolumeColor,
                    defecationFrequency: data.defecationFrequency,
                    stoolConsistency: data.stoolConsistency,
                    waterConsumption: data.waterConsumption,
                    appetiteChanges: data.appetiteChanges,
                    mobilityJumping: data.mobilityJumping,
                    coatQuality: data.coatQuality,
                    moodChanges: data.moodChanges,
                    createdAt: data.createdAt,
                    databaseId: data.databaseId
                )
            }
            
            await MainActor.run {
                self.healthData = updatedData
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    func addHealthData(_ healthData: HealthData) async {
        do {
            try await supabaseService.addHealthData(healthData)
            await fetchHealthData(for: healthData.catId)
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    // Convenience overloads to create and add HealthData
    func addHealthData(
        catId catId: UUID,
        userId: UUID,
        food: Double,
        toilet: Int,
        weight: Double,
        mood: String,
        urinationFrequency: Int? = nil,
        urineVolumeColor: String? = nil,
        defecationFrequency: Int? = nil,
        stoolConsistency: String? = nil,
        waterConsumption: Double? = nil,
        appetiteChanges: String? = nil,
        mobilityJumping: String? = nil,
        coatQuality: String? = nil,
        moodChanges: String? = nil
    ) async {
        guard let selectedCat = catService.selectedCat, let catDatabaseId = selectedCat.databaseId else {
            await MainActor.run { self.error = "No cat selected or not synced" }
            return
        }
        let data = HealthData(
            catId: catId,
            userId: userId,
            catDatabaseId: catDatabaseId,
            food: food,
            toilet: toilet,
            weight: weight,
            mood: mood,
            urinationFrequency: urinationFrequency,
            urineVolumeColor: urineVolumeColor,
            defecationFrequency: defecationFrequency,
            stoolConsistency: stoolConsistency,
            waterConsumption: waterConsumption,
            appetiteChanges: appetiteChanges,
            mobilityJumping: mobilityJumping,
            coatQuality: coatQuality,
            moodChanges: moodChanges
        )
        await addHealthData(data)
    }
    
    func updateHealthData(_ healthData: HealthData) async {
        do {
            try await supabaseService.updateHealthData(healthData)
            await fetchHealthData(for: healthData.catId)
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    // Convenience overload for updating with edited fields
    func updateHealthData(
        _ existing: HealthData,
        food: Double,
        toilet: Int,
        weight: Double,
        mood: String,
        urinationFrequency: Int?,
        urineVolumeColor: String?,
        defecationFrequency: Int?,
        stoolConsistency: String?,
        waterConsumption: Double?,
        appetiteChanges: String?,
        mobilityJumping: String?,
        coatQuality: String?,
        moodChanges: String?
    ) async {
        let updated = HealthData(
            id: existing.id,
            catId: existing.catId,
            userId: existing.userId,
            catDatabaseId: existing.catDatabaseId,
            food: food,
            toilet: toilet,
            weight: weight,
            mood: mood,
            urinationFrequency: urinationFrequency,
            urineVolumeColor: urineVolumeColor,
            defecationFrequency: defecationFrequency,
            stoolConsistency: stoolConsistency,
            waterConsumption: waterConsumption,
            appetiteChanges: appetiteChanges,
            mobilityJumping: mobilityJumping,
            coatQuality: coatQuality,
            moodChanges: moodChanges,
            createdAt: existing.createdAt,
            databaseId: existing.databaseId
        )
        await updateHealthData(updated)
    }
    
    func getHealthDataForCat(_ catId: UUID) -> [HealthData] {
        return healthData.filter { $0.catId == catId }
    }
    
    func getAveragesForCat(_ catId: UUID) -> (
        food: Double,
        toilet: Double,
        weight: Double,
        urinationFrequency: Double,
        defecationFrequency: Double,
        waterConsumption: Double
    ) {
        let catData = getHealthDataForCat(catId)
        guard !catData.isEmpty else { return (0, 0, 0, 0, 0, 0) }
        
        let foodSum = catData.reduce(0) { $0 + $1.food }
        let toiletSum = catData.reduce(0) { $0 + $1.toilet }
        let weightSum = catData.reduce(0) { $0 + $1.weight }
        let count = Double(catData.count)
        
        // Optional numeric fields: average over present values
        let urinationValues = catData.compactMap { $0.urinationFrequency }.map { Double($0) }
        let defecationValues = catData.compactMap { $0.defecationFrequency }.map { Double($0) }
        let waterValues = catData.compactMap { $0.waterConsumption }
        
        let avgUrination = urinationValues.isEmpty ? 0 : (urinationValues.reduce(0, +) / Double(urinationValues.count))
        let avgDefecation = defecationValues.isEmpty ? 0 : (defecationValues.reduce(0, +) / Double(defecationValues.count))
        let avgWater = waterValues.isEmpty ? 0 : (waterValues.reduce(0, +) / Double(waterValues.count))
        
        return (
            food: foodSum / count,
            toilet: Double(toiletSum) / count,
            weight: weightSum / count,
            urinationFrequency: avgUrination,
            defecationFrequency: avgDefecation,
            waterConsumption: avgWater
        )
    }
    
    // MARK: - Reminder Methods
    
    func fetchReminders(for catId: UUID) async {
        guard let selectedCat = catService.selectedCat,
              let databaseId = selectedCat.databaseId else {
            await MainActor.run {
                self.error = "No cat selected or cat not synced with database"
            }
            return
        }
        
        do {
            let fetchedReminders = try await supabaseService.fetchReminders(for: databaseId)
            
            // Update the catId for each reminder
            let updatedReminders = fetchedReminders.map { reminder in
                CatReminder(
                    id: reminder.id,
                    catId: catId,
                    userId: reminder.userId,
                    lastVaccine: reminder.lastVaccine,
                    nextVaccine: reminder.nextVaccine,
                    lastParasite: reminder.lastParasite,
                    nextParasite: reminder.nextParasite,
                    databaseId: reminder.databaseId,
                    catDatabaseId: reminder.catDatabaseId
                )
            }
            
            await MainActor.run {
                self.reminders = updatedReminders
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }
    
    func addOrUpdateReminder(_ reminder: CatReminder) async {
        do {
            try await supabaseService.addOrUpdateReminder(reminder)
            await fetchReminders(for: reminder.catId)
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    // Convenience overload used by CatHealthTrackerScreen
    func addOrUpdateReminder(
        catId catId: UUID,
        userId: UUID,
        lastVaccine: Date?,
        nextVaccine: Date?,
        lastParasite: Date?,
        nextParasite: Date?
    ) async {
        guard let selectedCat = catService.selectedCat, let catDatabaseId = selectedCat.databaseId else {
            await MainActor.run { self.error = "No cat selected or cat not synced with database" }
            return
        }
        let reminder = CatReminder(
            id: UUID(),
            catId: catId,
            userId: userId,
            lastVaccine: lastVaccine,
            nextVaccine: nextVaccine,
            lastParasite: lastParasite,
            nextParasite: nextParasite,
            databaseId: nil,
            catDatabaseId: catDatabaseId
        )
        await addOrUpdateReminder(reminder)
    }
    
    func getReminderForCat(_ catId: UUID) -> CatReminder? {
        return reminders.first { $0.catId == catId }
    }
}