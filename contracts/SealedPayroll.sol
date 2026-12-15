// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {FHE, ebool, euint64, externalEuint64} from "@fhevm/solidity/lib/FHE.sol";
import {ZamaEthereumConfig} from "@fhevm/solidity/config/ZamaConfig.sol";

/// @title SealedPayroll — confidential payroll with an encrypted budget guard
/// @notice Salaries, balances and the remaining pool are FHE ciphertexts.
///         The contract checks "salary <= pool" on encrypted data: an
///         over-budget payment silently pays 0 instead of reverting, so a
///         revert can never leak that the salary exceeded the budget.
///         Addresses and timing stay public (as with all Zama tokens);
///         amounts do not. Testnet credits only — no real funds.
contract SealedPayroll is ZamaEthereumConfig {
    address public immutable employer;
    euint64 private _pool;
    euint64 private _totalPaid;
    mapping(address => euint64) private _balance;
    mapping(address => bool) public isEmployee;
    address[] public employees;
    uint256 public paymentCount;

    event Funded(uint256 indexed n);
    event Paid(address indexed employee, uint256 indexed n);
    event AuditorGranted(address indexed employee, address indexed auditor);

    error NotEmployer();
    error ZeroAddress();

    constructor() {
        employer = msg.sender;
    }

    modifier onlyEmployer() {
        if (msg.sender != employer) revert NotEmployer();
        _;
    }

    function fund(externalEuint64 amount, bytes calldata proof) external onlyEmployer {
        euint64 value = FHE.fromExternal(amount, proof);
        _pool = FHE.isInitialized(_pool) ? FHE.add(_pool, value) : value;
        FHE.allowThis(_pool);
        FHE.allow(_pool, employer);
        emit Funded(paymentCount);
    }

    /// @notice Pay an encrypted salary. If it exceeds the encrypted pool,
    ///         exactly 0 is paid — same gas path, no revert, no leak.
    function pay(address employee, externalEuint64 amount, bytes calldata proof) external onlyEmployer {
        if (employee == address(0)) revert ZeroAddress();
        euint64 salary = FHE.fromExternal(amount, proof);
        euint64 zero = FHE.asEuint64(0);
        ebool affordable = FHE.le(salary, _pool);
        euint64 paid = FHE.select(affordable, salary, zero);

        _pool = FHE.sub(_pool, paid);
        _totalPaid = FHE.isInitialized(_totalPaid) ? FHE.add(_totalPaid, paid) : paid;
        _balance[employee] =
            FHE.isInitialized(_balance[employee]) ? FHE.add(_balance[employee], paid) : paid;

        FHE.allowThis(_pool);
        FHE.allow(_pool, employer);
        FHE.allowThis(_totalPaid);
        FHE.allow(_totalPaid, employer);
        FHE.allowThis(_balance[employee]);
        FHE.allow(_balance[employee], employee);
        FHE.allow(_balance[employee], employer);

        if (!isEmployee[employee]) {
            isEmployee[employee] = true;
            employees.push(employee);
        }
        emit Paid(employee, ++paymentCount);
    }

    /// @notice Employee (or employer) grants an auditor decrypt rights to
    ///         one balance handle — selective disclosure, no custody.
    function grantAuditor(address employee, address auditor) external {
        if (msg.sender != employee && msg.sender != employer) revert NotEmployer();
        FHE.allow(_balance[employee], auditor);
        emit AuditorGranted(employee, auditor);
    }

    function pool() external view returns (euint64) { return _pool; }
    function totalPaid() external view returns (euint64) { return _totalPaid; }
    function balanceOf(address employee) external view returns (euint64) { return _balance[employee]; }
    function employeeCount() external view returns (uint256) { return employees.length; }
}
