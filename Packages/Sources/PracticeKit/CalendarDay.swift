/// 年・月・日（暦の日。`Calendar` に頼らず、Linux でも同じ結果にする）。
public struct CalendarDay: Sendable, Hashable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init(year: Int, month: Int, day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }
}
