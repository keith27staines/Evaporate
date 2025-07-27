//
//  Evaporation.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import Foundation
import Observation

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
    public private(set) var minPairDistance: Double = .infinity // Tracks minimum pairwise distance
    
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
        
        let velocityStdDev = .pi * sqrt(T) / 3 // sqrt(4*pi^2*T/(m*n))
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
        minPairDistance = .infinity
        for j in 0..<numParticles {
            if j == particleIndex { continue }
            let xj = positions[j]
            let r = abs(xi - xj)
            minPairDistance = min(minPairDistance, r) // Track minimum distance
            print(minPairDistance)
            let sign = xi > xj ? 1.0 : -1.0
            let accPair = coeffAccel * ljForce(r: r)
            acc += sign * accPair
        }
        
        return acc
    }
    
    // MARK: - Public Methods
    public func step() {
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
    }
    
    public func totalEnergy() -> Double {
        var kinetic = 0.0
        var potential = 0.0
        
        for v in velocities {
            kinetic += 0.5 * v * v
        }
        
        for i in 0..<numParticles {
            for j in (i + 1)..<numParticles {
                let r = abs(positions[i] - positions[j])
                potential += ljPotential(r: r)
            }
        }
        
        return kinetic + potential
    }
    
    /// Identifies clusters of particles with separations less than a cutoff.
    /// - Parameter cutoff: Maximum separation for particles to be in the same cluster (default: 1.5).
    /// - Returns: Array of cluster assignments (index i maps to cluster ID).
    public func identifyClusters(cutoff: Double = 2) -> [Int] {
        var clusters = [Int](repeating: -1, count: numParticles)
        var currentCluster = 0
        
        for i in 0..<numParticles {
            if clusters[i] == -1 {
                clusters[i] = currentCluster
                for j in (i + 1)..<numParticles {
                    if abs(positions[i] - positions[j]) < cutoff {
                        clusters[j] = currentCluster
                    }
                }
                currentCluster += 1
            }
        }
        
        return clusters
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
