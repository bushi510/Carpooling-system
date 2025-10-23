//
//  Ride.swift
//  CarpoolingSystem
//
//  Created by 王宗岩 on 2025/10/23.
//

import Foundation
import SwiftData

/// 拼车行程数据模型
@Model
final class Ride {
    // 唯一的行程 ID，SwiftData 自动处理
    
    // 行程拥有者的唯一 ID (未来用于 Firebase 或其他后端)
    var ownerID: String
    
    // 行程信息
    var startLocation: String
    var endLocation: String
    var departureTime: Date
    var availableSeats: Int
    var pricePerSeat: Int
    var notes: String
    
    // 行程状态 (例如: "Active", "Completed", "Cancelled")
    var status: String
    
    // 乘客列表 (未来用于管理加入行程的用户)
    var passengerIDs: [String]
    
    init(ownerID: String = UUID().uuidString,
         startLocation: String,
         endLocation: String,
         departureTime: Date,
         availableSeats: Int,
         pricePerSeat: Int,
         notes: String = "",
         status: String = "Active",
         passengerIDs: [String] = []) {
        
        self.ownerID = ownerID
        self.startLocation = startLocation
        self.endLocation = endLocation
        self.departureTime = departureTime
        self.availableSeats = availableSeats
        self.pricePerSeat = pricePerSeat
        self.notes = notes
        self.status = status
        self.passengerIDs = passengerIDs
    }
}
