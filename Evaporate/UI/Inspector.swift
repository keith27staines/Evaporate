//
//  Inspector.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import SwiftUI

struct InspectorView: View {
    
    var energy: Double
    var minPairDistance: Double
    var clusterCount: Int
    
    var resumeSimulation: () -> Void
    var pauseSimulation: () -> Void
    var timerIsValid: Bool
    var resetSimulation: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics")
                .font(.headline)
            Text("Energy: \(energy, specifier: "%.4f")")
            Text("Min Pair Distance: \(minPairDistance, specifier: "%.4f")")
            Text("Clusters: \(clusterCount)")
            
            Text("Controls")
                .font(.headline)
                .padding(.top, 20)
            HStack(spacing: 20) {
                Button(timerIsValid == true ? "Pause" : "Resume") {
                    if timerIsValid == true {
                        pauseSimulation()
                    } else {
                        resumeSimulation()
                    }
                }
                .frame(width: 100)
                .buttonStyle(BorderedProminentButtonStyle())
                
                Button("Reset") {
                    resetSimulation()
                }
                .frame(width: 100)
                .buttonStyle(BorderedProminentButtonStyle())
                Spacer()
                
            }.padding(.vertical)
            
        }
        .padding()
        .frame(width: 300)
        .background(.gray.opacity(0.1))
        
    }
}

#Preview {
    InspectorView(
        energy: -5.54325,
        minPairDistance: 1.543635,
        clusterCount: 3,
        resumeSimulation: {
        },
        pauseSimulation: {},
        timerIsValid: true,
        resetSimulation: {})
}

