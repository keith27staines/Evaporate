//
//  SimulationViewModel.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import SwiftUI

@MainActor
@Observable
class SimulationViewModel {
    let simulation: Simulation
    private(set) var energy: Double
    private(set) var meanPairDistance: Double
    private(set) var connectedStates: [ConnectedState]
    var temperature: Double = 1.0
    private(set) var maxSpeed: Double
    private(set) var kineticEnergy: Double
    private(set) var potentialEnergy: Double
    private(set) var liquidTemperature: Double
    private(set) var vaporTemperature: Double
    private(set) var stepCount: Int = 0
    private(set) var history = History()
    private(set) var timer: Timer?
    private let updateInterval: TimeInterval = 1.0 / 30.0 // 30 FPS
    
    init(simulation: Simulation) {
        self.simulation = simulation
        self.energy = simulation.totalEnergy()
        self.meanPairDistance = simulation.meanPairSeparation
        self.connectedStates = simulation.assignConnectedStates()
        self.maxSpeed = simulation.maxSpeed
        self.kineticEnergy = simulation.kineticEnergy()
        self.potentialEnergy = simulation.potentialEnergy()
        self.liquidTemperature = simulation.liquidTemperature
        self.vaporTemperature = simulation.vaporTemperature
    }
    
    func startSimulation() {
        timer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { [weak self] _ in
            Task.detached(priority: .background) {
                await self?.performSimulationStep()
            }
        }
    }
    
    func stopSimulation() {
        timer?.invalidate()
        timer = nil
    }
    
    func resetSimulation(T: Double) {
        stopSimulation()
        do {
            let newSim = try Simulation(numParticles: simulation.numParticles, T: T, dt: simulation.dt)
            simulation.positions = newSim.positions
            simulation.velocities = newSim.velocities
            energy = newSim.totalEnergy()
            meanPairDistance = .infinity
            connectedStates = newSim.assignConnectedStates()
            maxSpeed = newSim.maxSpeed
            kineticEnergy = newSim.kineticEnergy()
            potentialEnergy = newSim.potentialEnergy()
            history = History()
            stepCount = 0
            startSimulation()
        } catch {
            print("Reset failed: \(error)")
        }
    }
    
    @MainActor
    private func performSimulationStep() async {
        simulation.step()
        energy = simulation.totalEnergy()
        meanPairDistance = simulation.meanPairSeparation
        connectedStates = simulation.assignConnectedStates()
        maxSpeed = simulation.maxSpeed
        kineticEnergy = simulation.kineticEnergy()
        potentialEnergy = simulation.potentialEnergy()
        liquidTemperature = simulation.liquidTemperature
        vaporTemperature = simulation.vaporTemperature
        
        let time = Double(stepCount) * simulation.dt
        let timestampedLiquidTemperature = TimestampedValue(time: time, value: liquidTemperature)
        let timestampedVaporTemperature = TimestampedValue(time: time, value: vaporTemperature)
        history.series[0].timestampedValues.append(timestampedLiquidTemperature)
        history.series[1].timestampedValues.append(timestampedVaporTemperature)

        stepCount += 1
    }
}
