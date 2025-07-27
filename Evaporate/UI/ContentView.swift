//
//  ContentView.swift
//  Evaporate
//
//  Created by Keith Staines on 13/07/2025.
//

import SwiftUI
import Observation

/// View model to manage simulation updates and state.
@MainActor
@Observable
class SimulationViewModel {
    let simulation: Simulation
    var energy: Double
    var minPairDistance: Double
    var clusterCount: Int
    private(set) var timer: Timer?
    private let updateInterval: TimeInterval = 1.0 / 30.0 // 30 FPS
    
    init(simulation: Simulation) {
        self.simulation = simulation
        self.energy = simulation.totalEnergy()
        self.minPairDistance = simulation.minPairDistance
        self.clusterCount = Set(simulation.identifyClusters()).count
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
            minPairDistance = .infinity
            clusterCount = Set(newSim.identifyClusters()).count
            startSimulation()
        } catch {
            print("Reset failed: \(error)")
        }
    }
    
    @MainActor
    private func performSimulationStep() async {
        simulation.step()
        energy = simulation.totalEnergy()
        minPairDistance = simulation.minPairDistance
        clusterCount = Set(simulation.identifyClusters()).count
    }
}

/// SwiftUI view to visualize the 1D simulation.
struct SimulationView: View {
    @State private var viewModel: SimulationViewModel
    
    init(simulation: Simulation) {
        _viewModel = State(wrappedValue: SimulationViewModel(simulation: simulation))
    }
    
    var body: some View {
        HStack {
            particleView
            InspectorView(
                energy: viewModel.energy,
                minPairDistance: viewModel.minPairDistance,
                clusterCount: viewModel.clusterCount,
                resumeSimulation: viewModel.startSimulation,
                pauseSimulation: viewModel.stopSimulation,
                timerIsValid: viewModel.timer?.isValid == true,
                resetSimulation: { viewModel.resetSimulation(T: 1.1) }
            )
        }
        .onAppear {
            viewModel.startSimulation()
        }
        .onDisappear {
            viewModel.stopSimulation()
        }
    }
    
    var particleView: some View {
        GeometryReader { geometry in
            ZStack {
                Rectangle()
                    .fill(.gray)
                    .frame(height: 2)
                    .position(x: geometry.size.width / 2, y: geometry.size.height)
                
                ForEach(0..<viewModel.simulation.numParticles, id: \.self) { index in
                    let clusterID = viewModel.simulation.identifyClusters()[index]
                    Circle()
                        .fill(clusterColor(for: clusterID))
                        .frame(width: 10, height: 10)
                        .position(
                            x: geometry.size.width / 2,
                            y: mapPosition(
                                viewModel.simulation.positions[index],
                                height: geometry.size.height,
                                maxPosition: 20
                            )
                        )
                }
            }
        }
        .padding()
        .frame(width: 100)
    }
    
    var inspectorView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics")
                .font(.headline)
            Text("Energy: \(viewModel.energy, specifier: "%.4f")")
            Text("Min Pair Distance: \(viewModel.minPairDistance, specifier: "%.4f")")
            Text("Clusters: \(viewModel.clusterCount)")
            
            Text("Controls")
                .font(.headline)
            Button(viewModel.timer?.isValid == true ? "Pause" : "Resume") {
                if viewModel.timer?.isValid == true {
                    viewModel.stopSimulation()
                } else {
                    viewModel.startSimulation()
                }
            }
            Button("Reset") {
                viewModel.resetSimulation(T: 1.0)
            }
        }
        .padding()
        .frame(width: 500)
        .background(.gray.opacity(0.1))
    }
    
    private func mapPosition(_ x: Double, height: CGFloat, maxPosition: Double) -> CGFloat {
        let normalized = x / maxPosition
        return height * (1 - normalized)
    }
    
    private func clusterColor(for clusterID: Int) -> Color {
        let colors: [Color] = [.blue, .red, .green, .purple, .orange]
        return colors[clusterID % colors.count]
    }
}

/// App entry point
@main
struct MolecularDynamicsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        do {
            let sim = try Simulation(numParticles: 10, T: 1.0, dt: 0.01)
            return AnyView(SimulationView(simulation: sim))
        } catch {
            return AnyView(Text("Failed to initialize simulation: \(error)"))
        }
    }
}
