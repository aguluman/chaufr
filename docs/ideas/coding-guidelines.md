Critical Programming Errors can also be classified per CISQ Characteristics. Basic example below:

    >Reliability
        Avoid software patterns that will lead to unexpected behavior (Uninitialized variable, null pointers, etc.)
        Methods, procedures and functions doing Insert, Update, Delete, Create Table or Select must include error management
        Multi-thread functions should be made thread safe, for instance servlets or struts action classes must not have instance/non-final static fields

    >Efficiency
        Ensure centralization of client requests (incoming and data) to reduce network traffic.
        Avoid SQL queries that don't use an index against large tables in a loop.
        Appropriate interactions with expensive and/or remote resources.
        Data access performance and data management.
        Memory, network and disk space management.

    >Security
        Avoid fields in servlet classes that are not final static
        Avoid data access without including error management
        Check control return codes and implement error handling mechanisms
        Ensure input validation to avoid cross-site scripting flaws or SQL injections flaws

    >Maintainability
        Deep inheritance trees and nesting should be avoided to improve comprehensibility
        Modules should be loosely coupled (fanout, intermediaries) to avoid propagation of modifications
        Enforce homogeneous naming conventions