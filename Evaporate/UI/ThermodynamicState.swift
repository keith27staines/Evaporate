//
//  ThermodynamicState.swift
//  Evaporate
//
//  Created by Keith Staines on 27/07/2025.
//

import Foundation

struct History: Identifiable {
    var id = UUID()
    var series = [
        TimeSeries(type: .vaporTemperature, timestampedValues: []),
        TimeSeries(type: .liquidTemperature, timestampedValues: [])
    ]
}

struct TimeSeries: Identifiable {
    var type: TimeSeriesType
    var timestampedValues: [TimestampedValue]
    
    var id: TimeSeriesType { type }
}

struct TimestampedValue: Identifiable {
    let time: Double
    let value: Double
    var id: Double { time }
}

enum TimeSeriesType: String {
    case vaporTemperature = "Vapor Temperature"
    case liquidTemperature = "Liquid Temperature"
}
