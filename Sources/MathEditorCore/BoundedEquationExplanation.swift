/// Rule explanations only for results independently rechecked by a bounded solver.
public enum BoundedEquationExplanation {
    public static func steps(for snapshot: EditorSnapshot, result: String) -> [String]? {
        if LinearRationalEquation.isCandidate(snapshot) {
            guard (try? LinearRationalEquation.solve(snapshot)) == result else { return nil }
            return ["分式等于零要求分子为零，同时分母不能为零。", "求解分子并检查原分母的排除点。", "结论：\(result)。"]
        }
        if LinearSquareRootEquation.isCandidate(snapshot) {
            guard (try? LinearSquareRootEquation.solve(snapshot)) == result else { return nil }
            if result == "无实数解" { return ["平方根的值非负，不能等于负数。", "结论：无实数解。"] }
            return ["平方根的值非负，先确认等式另一侧非负。", "两侧平方，求解一次方程，并代回检查被开方数。", "结论：\(result)。"]
        }
        if LinearAbsoluteEquation.isCandidate(snapshot) {
            guard (try? LinearAbsoluteEquation.solve(snapshot)) == result else { return nil }
            if result == "无实数解" { return ["绝对值非负，不能等于负数。", "结论：无实数解。"] }
            return ["右侧非负时，分别令绝对值内部等于右侧及其相反数。", "求解并检查两个分支；相同的解只保留一次。", "结论：\(result)。"]
        }
        if IntegerExponentialEquation.isCandidate(snapshot) {
            guard (try? IntegerExponentialEquation.solve(snapshot)) == result else { return nil }
            if result == "无实数解" { return ["正数底数的实数次幂始终为正，不能等于非正数。", "结论：无实数解。"] }
            return ["检查目标值或其倒数是否为底数的整数次幂。", "底数大于 1，指数函数严格递增，验证出的指数是唯一解。", "结论：\(result)。"]
        }
        if SameBaseExponentialEquation.isCandidate(snapshot) {
            guard (try? SameBaseExponentialEquation.solve(snapshot)) == result else { return nil }
            return ["同底指数函数的底数大于 1，因此两侧相等时指数相等。", "求解得到的一次方程，并代回核对指数。", "结论：\(result)。"]
        }
        return nil
    }
}
