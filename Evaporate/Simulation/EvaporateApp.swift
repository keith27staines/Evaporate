//
//  EvaporateApp.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import SwiftUI

@main
struct EvaporateApp: App {
    
    @State var sim = try! Simulation(numParticles: 10, T: 0.9, dt: 0.01)
    
    var body: some Scene {
        WindowGroup {
            SimulationView(simulation: sim)
        }
    }
}

