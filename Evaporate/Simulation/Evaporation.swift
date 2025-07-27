//
//  Evaporation.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import Foundation
import Observation

/// State of a particle's connection to its neighbors based on escape velocity.
public enum ConnectedState {
    case connectedTop
    case connectedBottom
    case connectedBoth
    case disconnected
}

/// Errors that can occur during simulation initialization.
public enum SimulationError: Error {
    /// The number of particles must be positive.
    case invalidParticleCount(Int)
    /// The timestep must be positive.
    case invalidTimestep(Double)
    /// The repulsive exponent must be greater than the attractive exponent.
    case invalidExponents(repulsive: Double, attractive: Double)
}

/// Generates a pair of normally distributed random numbers using the Box-Muller transform.
public func boxMullerTransform(mean: Double = 0.0, stdDev: Double) -> (Double, Double) {
    let u1 = Double.random(in: 1e-10...1) // Avoid log(0)
    let u2 = Double.random(in: 0...1)
    let z0 = sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    let z1 = sqrt(-2 * log(u1)) * sin(2 * .pi * u2)
    return (mean + stdDev * z0, mean + stdDev * z1)
}

/// 1D molecular dynamics simulation for evaporation and boiling with a softened Lennard-Jones potential.
@Observable
public class Simulation {
    // MARK: - Private Constants
    private let repulsiveExponent: Double = 9.0 // LJ repulsive exponent
    private let attractiveExponent: Double = 4.0 // LJ attractive exponent
    private let coeffRepulsive: Double // n / (m - n)
    private let coeffAttractive: Double // m / (m - n)
    private let coeffForce: Double // m * n / (m - n)
    private let coeffAccel: Double // 4 * pi^2 / (m * n)
    
    // Physical constants for unit conversion
    private let epsilonPhysical: Double = 0.01 // eV
    private let sigma: Double = 1e-9 // m
    private let mass: Double = 1.67e-27 // kg (hydrogen-like)
    
    // MARK: - Public Properties
    public let numParticles: Int
    public let dt: Double
    public var positions: [Double]
    public var velocities: [Double]
    public private(set) var meanPairSeparation: Double = 0
    
    // Update public properties, removing meanSpeed
    public var maxSpeed: Double {
        velocities.map { abs($0) }.max() ?? 0.0
    }

    // Replace totalEnergy with separate methods
    public func kineticEnergy() -> Double {
        var ke = 0.0
        for v in velocities {
            ke += 0.5 * v * v
        }
        return ke
    }

    public func potentialEnergy() -> Double {
        var pe = 0.0
        for i in 0..<numParticles {
            for j in (i + 1)..<numParticles {
                let r = abs(positions[i] - positions[j])
                pe += ljPotential(r: r)
            }
        }
        return pe
    }

    public func totalEnergy() -> Double {
        kineticEnergy() + potentialEnergy()
    }
    
    // Add to public methods in Simulation class
    public func classifyPhases() -> ([Bool], [Bool]) {
        let evaporationHeight = 1.5 * Double(numParticles)
        let isVapor = positions.map { $0 >= evaporationHeight }
        let isLiquid = positions.map { $0 < evaporationHeight }
        return (isLiquid, isVapor)
    }

    public func temperatureForPhase(isPhase: [Bool]) -> Double {
        let phaseVelocities = zip(velocities, isPhase).filter { $0.1 }.map { $0.0 }
        guard !phaseVelocities.isEmpty else { return 0.0 }
        let ke = phaseVelocities.reduce(0.0) { $0 + 0.5 * $1 * $1 }
        return (2.0 * ke) / Double(phaseVelocities.count)
    }

    public var liquidTemperature: Double {
        let (isLiquid, _) = classifyPhases()
        return temperatureForPhase(isPhase: isLiquid)
    }

    public var vaporTemperature: Double {
        let (_, isVapor) = classifyPhases()
        return temperatureForPhase(isPhase: isVapor)
    }
    
    // MARK: - Initialization
    public init(numParticles: Int, T: Double, dt: Double = 0.01) throws {
        guard numParticles > 0 else { throw SimulationError.invalidParticleCount(numParticles) }
        guard dt > 0 else { throw SimulationError.invalidTimestep(dt) }
        guard repulsiveExponent > attractiveExponent else {
            throw SimulationError.invalidExponents(repulsive: repulsiveExponent, attractive: attractiveExponent)
        }
        
        self.numParticles = numParticles
        self.dt = dt
        self.coeffRepulsive = attractiveExponent / (repulsiveExponent - attractiveExponent)
        self.coeffAttractive = repulsiveExponent / (repulsiveExponent - attractiveExponent)
        self.coeffForce = repulsiveExponent * attractiveExponent / (repulsiveExponent - attractiveExponent)
        self.coeffAccel = 4 * .pi * .pi / (repulsiveExponent * attractiveExponent)
        
        self.positions = (0..<numParticles).map { Double($0 + 1) }
        
        let velocityStdDev = .pi * sqrt(T) / 3
        var velocities: [Double] = []
        for _ in 0..<(numParticles / 2) {
            let (v1, v2) = boxMullerTransform(mean: 0.0, stdDev: velocityStdDev)
            velocities.append(v1)
            velocities.append(v2)
        }
        if numParticles % 2 == 1 {
            let (v, _) = boxMullerTransform(mean: 0.0, stdDev: velocityStdDev)
            velocities.append(v)
        }
        
        let meanVelocity = velocities.reduce(0, +) / Double(numParticles)
        self.velocities = velocities.map { $0 - meanVelocity }
    }
    
    // MARK: - Internal Methods
    internal func ljPotential(r: Double) -> Double {
        let rSafe = max(r, 1e-10)
        let repulsiveTerm = pow(rSafe, -repulsiveExponent)
        let attractiveTerm = pow(rSafe, -attractiveExponent)
        return coeffRepulsive * repulsiveTerm - coeffAttractive * attractiveTerm
    }
    
    internal func ljForce(r: Double) -> Double {
        let rSafe = max(r, 1e-10)
        let termN = pow(rSafe, -attractiveExponent - 1)
        let termM = pow(rSafe, -repulsiveExponent - 1)
        return -coeffForce * (termN - termM)
    }
    
    internal func totalAcceleration(particleIndex: Int) -> Double {
        var acc = 0.0
        let xi = positions[particleIndex]
        
        // Add LJ potential with the wall for the bottom particle (i = 0)
        if particleIndex == 0 {
            let rWall = xi // Distance from x = 0
            let fWall = ljForce(r: rWall) // Force is negative, pulling toward x = 0
            acc += coeffAccel * fWall // Add wall force contribution
        }
        
        for j in 0..<numParticles {
            if j == particleIndex { continue }
            let xj = positions[j]
            let r = abs(xi - xj)
            let sign = xi > xj ? 1.0 : -1.0
            let accPair = coeffAccel * ljForce(r: r)
            acc += sign * accPair
        }
        
        return acc
    }
    
    // MARK: - Public Methods
    public func step() {
        
        var totalNeighborSeparation = 0.0
        var neighborCount = 0.0
        
        for i in 0..<numParticles - 1 { // Only up to second-to-last particle for neighbors
            let r = abs(positions[i + 1] - positions[i])
            totalNeighborSeparation += r
            neighborCount += 1.0
        }
        meanPairSeparation = totalNeighborSeparation / neighborCount
        
        var accelerations = positions.map { _ in 0.0 }
        for i in 0..<numParticles {
            accelerations[i] = totalAcceleration(particleIndex: i)
        }
        
        for i in 0..<numParticles {
            positions[i] += velocities[i] * dt + 0.5 * accelerations[i] * dt * dt
            velocities[i] += 0.5 * accelerations[i] * dt
            
            if positions[i] <= 0 {
                positions[i] = -positions[i]
                velocities[i] = -velocities[i]
            }
        }
        
        var newAccelerations = positions.map { _ in 0.0 }
        for i in 0..<numParticles {
            newAccelerations[i] = totalAcceleration(particleIndex: i)
        }
        
        for i in 0..<numParticles {
            velocities[i] += 0.5 * newAccelerations[i] * dt
        }
        
        // Assign connected states after each step
        _ = assignConnectedStates() // Update states, not stored here but in ViewModel
    }
    
    /// Computes the escape velocity for a given separation with a non-zero baseline.
    internal func escapeVelocity(r: Double) -> Double {
        let vMin = sqrt(2.0 * 1.0) // Baseline escape velocity at r = 1, V_min = -1
        let deltaV = ljPotential(r: r) + 1.0 // Energy difference from minimum
        return sqrt(2.0 * max(0.0, deltaV)) + vMin // Add baseline to ensure non-zero
    }
    
    /// Assigns connected states based on relative velocities and direction.
    public func assignConnectedStates() -> [ConnectedState] {
        var states = [ConnectedState](repeating: .disconnected, count: numParticles)
        
        for i in 0..<numParticles {
            let vi = velocities[i]
            let xi = positions[i]
            
            // Check below neighbor (i-1)
            if i > 0 {
                let xBelow = positions[i - 1]
                let rBelow = xi - xBelow // Signed distance
                let vBelow = velocities[i - 1]
                let vRel = vi - vBelow // Relative velocity
                let vEscape = escapeVelocity(r: abs(rBelow))
                // Disconnect only if moving apart (vRel * rBelow > 0) and speed exceeds escape
                if vRel * rBelow > 0 && abs(vRel) > vEscape {
                    states[i] = .disconnected
                } else if abs(vRel) < vEscape {
                    states[i] = states[i] == .disconnected ? .connectedBottom : .connectedBoth
                }
            }
            
            // Check above neighbor (i+1)
            if i < numParticles - 1 {
                let xAbove = positions[i + 1]
                let rAbove = xAbove - xi // Signed distance
                let vAbove = velocities[i + 1]
                let vRel = vi - vAbove // Relative velocity
                let vEscape = escapeVelocity(r: abs(rAbove))
                if vRel * rAbove > 0 && abs(vRel) > vEscape {
                    states[i] = .disconnected
                } else if abs(vRel) < vEscape {
                    states[i] = states[i] == .disconnected ? .connectedTop : .connectedBoth
                }
            }
        }
        
        return states
    }
    public func physicalTime(t: Double) -> Double {
        let epsilonJ = epsilonPhysical * 1.602176634e-19
        let tau = sqrt(mass * sigma * sigma / epsilonJ)
        let T_SHM = 2 * .pi * tau / sqrt(repulsiveExponent * attractiveExponent)
        return t * T_SHM
    }
    
    public func physicalPosition(x: Double) -> Double {
        return x * sigma
    }
    
    public func physicalVelocity(v: Double) -> Double {
        let epsilonJ = epsilonPhysical * 1.602176634e-19
        let tau = sqrt(mass * sigma * sigma / epsilonJ)
        let T_SHM = 2 * .pi * tau / sqrt(repulsiveExponent * attractiveExponent)
        return v * sigma / T_SHM
    }
    
    public func physicalEnergy(E: Double) -> Double {
        return E * epsilonPhysical
    }
    
    public func physicalTemperature(T: Double) -> Double {
        let kB = 8.617333262e-5 // eV/K
        return T * epsilonPhysical / kB
    }
}
