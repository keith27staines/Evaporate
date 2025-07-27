//
//  SimulationView.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import SwiftUI
import Charts

struct SimulationView: View {
    @State private var viewModel: SimulationViewModel
    
    init(simulation: Simulation) {
        _viewModel = State(wrappedValue: SimulationViewModel(simulation: simulation))
    }
    
    var body: some View {
        HStack {
            particleView
            temperatureChart
            InspectorView(
                energy: viewModel.energy,
                meanNeighborDistance: viewModel.meanPairDistance,
                connectedCount: viewModel.connectedStates.filter { $0 != .disconnected }.count,
                resumeSimulation: viewModel.startSimulation,
                pauseSimulation: viewModel.stopSimulation,
                timerIsValid: viewModel.timer?.isValid == true,
                resetSimulation: viewModel.resetSimulation,
                temperature: $viewModel.temperature,
                maxSpeed: viewModel.maxSpeed,
                kineticEnergy: viewModel.kineticEnergy,
                potentialEnergy: viewModel.potentialEnergy,
                liquidTemperature: viewModel.liquidTemperature,
                vaporTemperature: viewModel.vaporTemperature
            )
        }
    }
    
    var temperatureChart: some View {
        Chart(viewModel.history.series) { series in
            ForEach(series.timestampedValues) { timestampedValue in
                LineMark(
                    x: .value("Time", timestampedValue.time),
                    y: .value(series.id.rawValue, timestampedValue.value)
                )
                .foregroundStyle(by: .value("line", series.id.rawValue))
            }

        }
        .chartXAxis {
            AxisMarks(values: .automatic) { value in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .frame(width: 400, height: 200)
        .padding()
    }
    
    var particleView: some View {
        GeometryReader { geometry in
            ZStack {
                Rectangle()
                    .fill(.gray)
                    .frame(height: 2)
                    .position(x: geometry.size.width / 2, y: geometry.size.height)
                
                ForEach(0..<viewModel.simulation.numParticles, id: \.self) { index in
                    let state = viewModel.connectedStates[index]
                    ZStack {
                        Circle()
                            .fill(stateColor(for: state))
                            .frame(width: 10, height: 10)
                        Text("\(index)")
                            .font(.caption)
                            .foregroundColor(.white)
                            .offset(x: 10, y: 0)
                    }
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
    
    
    private func mapPosition(_ x: Double, height: CGFloat, maxPosition: Double) -> CGFloat {
        let normalized = x / maxPosition
        return height * (1 - normalized)
    }
    
    private func stateColor(for state: ConnectedState) -> Color {
        switch state {
        case .connectedBoth: return .blue
        case .connectedTop: return .green
        case .connectedBottom: return .green
        case .disconnected: return .red
        }
    }
}
