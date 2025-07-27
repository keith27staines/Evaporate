//
//  InspectorView.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import SwiftUI

struct InspectorView: View {
    var energy: Double
    var meanNeighborDistance: Double
    var connectedCount: Int
    var resumeSimulation: () -> Void
    var pauseSimulation: () -> Void
    var timerIsValid: Bool
    var resetSimulation: (Double) -> Void
    @Binding var temperature: Double
    var maxSpeed: Double
    var kineticEnergy: Double
    var potentialEnergy: Double
    var liquidTemperature: Double
    var vaporTemperature: Double
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics")
                .font(.headline)
            Text("Total Energy: \(energy, specifier: "%.4f")")
            Text("Mean Neighbor Distance: \(meanNeighborDistance, specifier: "%.4f")")
            Text("Connected: \(connectedCount)/\(energy != 0.0 ? 10 : 0)")
            Text("Max Speed: \(maxSpeed, specifier: "%.4f")")
            Text("Kinetic Energy: \(kineticEnergy, specifier: "%.4f")")
            Text("Potential Energy: \(potentialEnergy, specifier: "%.4f")")
            Text("Liquid Temperature: \(liquidTemperature, specifier: "%.4f")")
            Text("Vapor Temperature: \(vaporTemperature, specifier: "%.4f")")
            
            Text("Controls")
                .font(.headline)
                .padding(.top, 20)
            HStack(spacing: 20) {
                Button(timerIsValid ? "Pause" : "Resume") {
                    if timerIsValid {
                        pauseSimulation()
                    } else {
                        resumeSimulation()
                    }
                }
                .frame(width: 100)
                .buttonStyle(BorderedProminentButtonStyle())
                .disabled(!timerIsValid && energy == 0.0)
                
                Button(energy == 0.0 ? "Start" : "Reset") {
                    resetSimulation(temperature)
                }
                .frame(width: 100)
                .buttonStyle(BorderedProminentButtonStyle())
                .disabled(timerIsValid)
                Spacer()
            }
            .padding(.vertical)
            
            Text("Initial Temperature")
                .font(.subheadline)
            Slider(value: $temperature, in: 0.0...2.0, step: 0.01) { _ in
                // Update on next reset
            }
            .disabled(timerIsValid)
            .frame(width: 200)
        }
        .padding()
        .frame(width: 300)
        .background(.gray.opacity(0.1))
    }
}

#Preview {
    InspectorView(
        energy: -5.54325,
        meanNeighborDistance: 1.543635,
        connectedCount: 7,
        resumeSimulation: {},
        pauseSimulation: {},
        timerIsValid: true,
        resetSimulation: {_ in },
        temperature: .constant(1.0),
        maxSpeed: 0.1,
        kineticEnergy: 0.05,
        potentialEnergy: -5.6,
        liquidTemperature: 0.8,
        vaporTemperature: 1.2
    )
}
