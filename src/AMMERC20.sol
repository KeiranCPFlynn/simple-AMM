// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title AMMERC20
 * @notice ERC20 implementation for AMM LP tokens
 * @dev Minimal but complete ERC20 for liquidity provider tokens
 */
contract AMMERC20 {
    // ============ ERC20 State Variables ============

    string public constant name = "AMM LP Token";
    string public constant symbol = "AMM-LP";
    uint8 public constant decimals = 18;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    // ============ Events ============

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    // ============ ERC20 Functions ============

    /**
     * @notice Transfer LP tokens to another address
     * @param to Recipient address
     * @param value Amount to transfer
     * @return success True if transfer succeeded
     */
    function transfer(address to, uint256 value) external returns (bool) {
        _transfer(msg.sender, to, value);
        return true;
    }

    /**
     * @notice Approve an address to spend LP tokens
     * @param spender Address to approve
     * @param value Amount to approve
     * @return success True if approval succeeded
     */
    function approve(address spender, uint256 value) external returns (bool) {
        allowance[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    /**
     * @notice Transfer LP tokens from one address to another
     * @param from Sender address
     * @param to Recipient address
     * @param value Amount to transfer
     * @return success True if transfer succeeded
     */
    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        require(allowance[from][msg.sender] >= value, "AMMERC20: INSUFFICIENT_ALLOWANCE");
        allowance[from][msg.sender] -= value;
        _transfer(from, to, value);
        return true;
    }

    // ============ Internal Functions ============

    /**
     * @notice Internal transfer function
     * @param from Sender address
     * @param to Recipient address
     * @param value Amount to transfer
     */
    function _transfer(address from, address to, uint256 value) internal {
        require(balanceOf[from] >= value, "AMMERC20: INSUFFICIENT_BALANCE");
        balanceOf[from] -= value;
        balanceOf[to] += value;
        emit Transfer(from, to, value);
    }

    /**
     * @notice Mint LP tokens
     * @param to Address to mint to
     * @param value Amount to mint
     */
    function _mint(address to, uint256 value) internal {
        balanceOf[to] += value;
        totalSupply += value;
        emit Transfer(address(0), to, value);
    }

    /**
     * @notice Burn LP tokens
     * @param from Address to burn from
     * @param value Amount to burn
     */
    function _burn(address from, uint256 value) internal {
        balanceOf[from] -= value;
        totalSupply -= value;
        emit Transfer(from, address(0), value);
    }
}
