import Foundation
import PracticeKit

extension CalendarDay {
  /// きょうの日（おたのしみ ボックスの中身を決める。同じ子・同じ日なら同じ）。
  static func today(now: Date = Date(), calendar: Calendar = .current) -> CalendarDay {
    #if DEBUG
      // 確かめ用: `-today 2026-07-20` でその日にする。
      if let text = UserDefaults.standard.string(forKey: "today") {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        if parts.count == 3 { return CalendarDay(year: parts[0], month: parts[1], day: parts[2]) }
      }
    #endif
    let parts = calendar.dateComponents([.year, .month, .day], from: now)
    return CalendarDay(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
  }
}
