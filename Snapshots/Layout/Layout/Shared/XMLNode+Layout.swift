//  Copyright © 2017 Schibsted. All rights reserved.

import Foundation

public extension XMLNode {
    internal var isLayout: Bool {
        switch self {
        case let .node(name, attributes, children):
            guard name.isCapitalized else {
                return false
            }
            for key in attributes.keys {
                if layoutSymbols.contains(key) {
                    return true
                }
                if key.hasPrefix("layer.") {
                    return true
                }
            }
            return children.isLayout
        default:
            return false
        }
    }

    var isParameter: Bool {
        switch self {
        case .node("param", _, _):
            return true
        default:
            return false
        }
    }

    var isMacro: Bool {
        switch self {
        case .node("macro", _, _):
            return true
        default:
            return false
        }
    }

    var isChildren: Bool {
        switch self {
        case .node("children", _, _):
            return true
        default:
            return false
        }
    }

    var isParameterOrMacro: Bool {
        return isParameter || isMacro
    }

    var parameters: [String: String] {
        var params = [String: String]()
        for child in children where child.isParameter {
            let attributes = child.attributes
            if let name = attributes["name"], let type = attributes["type"] {
                params[name] = type
            }
        }
        return params
    }
}

extension Collection where Iterator.Element == XMLNode {
    var isLayout: Bool {
        for node in self where node.isLayout {
            return true
        }
        return false
    }
}
