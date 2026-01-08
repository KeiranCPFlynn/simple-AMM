// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {MockERC20} from "./MockERC20.sol";

/**
 * @title SimplePair
 * @notice A simple AMM implementation using the constant product formula (x * y = k)
 * @dev This is Phase 1 - includes inline ERC20 for LP tokens, basic liquidity and swap functions
 */
contract SimplePair {
    // ============ State Variables ============

    // Token addresses
    address public token0;
    address public token1;

    // Reserves
    uint256 public reserve0;
    uint256 public reserve1;

    // LP Token (inline ERC20)
    string public constant name = "Simple LP Token";
    string public constant symbol = "SLP";
    uint8 public constant decimals = 18;
    uint256 public totalSupply;

    // Minimum liquidity locked forever
    uint256 public constant MINIMUM_LIQUIDITY = 1000;

    // LP token balances and allowances
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    // ============ Events ============

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event Mint(address indexed sender, uint256 amount0, uint256 amount1, uint256 liquidity);
    event Burn(address indexed sender, uint256 amount0, uint256 amount1, uint256 liquidity);
    event Swap(address indexed sender, uint256 amount0In, uint256 amount1In, uint256 amount0Out, uint256 amount1Out);
    event Sync(uint256 reserve0, uint256 reserve1);

    // ============ Constructor ============

    /**
     * @notice Initialize the pair with two tokens
     * @param _token0 Address of first token
     * @param _token1 Address of second token
     */
    constructor(address _token0, address _token1) {
        require(_token0 != address(0) && _token1 != address(0), "SimplePair: ZERO_ADDRESS");
        require(_token0 != _token1, "SimplePair: IDENTICAL_ADDRESSES");
        token0 = _token0;
        token1 = _token1;
    }

    // ============ ERC20 Functions ============

    /**
     * @notice Transfer LP tokens to another address
     * @param to Recipient address
     * @param value Amount to transfer
     * @return success True if transfer succeeded
     */
    function transfer(address to, uint256 value) external returns (bool) {
        require(balanceOf[msg.sender] >= value, "SimplePair: INSUFFICIENT_BALANCE");
        balanceOf[msg.sender] -= value;
        balanceOf[to] += value;
        emit Transfer(msg.sender, to, value);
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
        require(balanceOf[from] >= value, "SimplePair: INSUFFICIENT_BALANCE");
        require(allowance[from][msg.sender] >= value, "SimplePair: INSUFFICIENT_ALLOWANCE");

        balanceOf[from] -= value;
        balanceOf[to] += value;
        allowance[from][msg.sender] -= value;

        emit Transfer(from, to, value);
        return true;
    }

    // ============ Core AMM Functions ============

    /**
     * @notice Add liquidity to the pool
     * @param amount0 Amount of token0 to add
     * @param amount1 Amount of token1 to add
     * @return liquidity Amount of LP tokens minted
     */
    function addLiquidity(uint256 amount0, uint256 amount1) external returns (uint256 liquidity) {
        require(amount0 > 0 && amount1 > 0, "SimplePair: INSUFFICIENT_AMOUNTS");

        // Transfer tokens to this contract
        MockERC20(token0).transferFrom(msg.sender, address(this), amount0);
        MockERC20(token1).transferFrom(msg.sender, address(this), amount1);

        // Calculate liquidity to mint
        if (totalSupply == 0) {
            // First liquidity provider
            // Use geometric mean minus minimum liquidity
            liquidity = _sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            // Lock minimum liquidity forever
            _mint(address(0), MINIMUM_LIQUIDITY);
        } else {
            // Subsequent liquidity providers get proportional shares
            // min((amount0 / reserve0), (amount1 / reserve1)) * totalSupply
            liquidity = _min((amount0 * totalSupply) / reserve0, (amount1 * totalSupply) / reserve1);
        }

        require(liquidity > 0, "SimplePair: INSUFFICIENT_LIQUIDITY_MINTED");

        // Mint LP tokens to sender
        _mint(msg.sender, liquidity);

        // Update reserves
        _update(MockERC20(token0).balanceOf(address(this)), MockERC20(token1).balanceOf(address(this)));

        emit Mint(msg.sender, amount0, amount1, liquidity);
    }

    /**
     * @notice Remove liquidity from the pool
     * @param liquidity Amount of LP tokens to burn
     * @return amount0 Amount of token0 returned
     * @return amount1 Amount of token1 returned
     */
    function removeLiquidity(uint256 liquidity) external returns (uint256 amount0, uint256 amount1) {
        require(liquidity > 0, "SimplePair: INSUFFICIENT_LIQUIDITY_BURNED");
        require(balanceOf[msg.sender] >= liquidity, "SimplePair: INSUFFICIENT_BALANCE");

        uint256 balance0 = MockERC20(token0).balanceOf(address(this));
        uint256 balance1 = MockERC20(token1).balanceOf(address(this));

        // Calculate proportional amounts
        amount0 = (liquidity * balance0) / totalSupply;
        amount1 = (liquidity * balance1) / totalSupply;

        require(amount0 > 0 && amount1 > 0, "SimplePair: INSUFFICIENT_LIQUIDITY_BURNED");

        // Burn LP tokens
        _burn(msg.sender, liquidity);

        // Transfer tokens back to sender
        MockERC20(token0).transfer(msg.sender, amount0);
        MockERC20(token1).transfer(msg.sender, amount1);

        // Update reserves
        _update(MockERC20(token0).balanceOf(address(this)), MockERC20(token1).balanceOf(address(this)));

        emit Burn(msg.sender, amount0, amount1, liquidity);
    }

    /**
     * @notice Swap tokens using the constant product formula
     * @param amount0Out Amount of token0 to receive
     * @param amount1Out Amount of token1 to receive
     * @dev Exactly one of amount0Out or amount1Out must be 0
     */
    function swap(uint256 amount0Out, uint256 amount1Out) external {
        require(amount0Out > 0 || amount1Out > 0, "SimplePair: INSUFFICIENT_OUTPUT_AMOUNT");
        require(amount0Out < reserve0 && amount1Out < reserve1, "SimplePair: INSUFFICIENT_LIQUIDITY");
        require(!(amount0Out > 0 && amount1Out > 0), "SimplePair: INVALID_OUTPUT_AMOUNTS");

        // Transfer output tokens
        if (amount0Out > 0) MockERC20(token0).transfer(msg.sender, amount0Out);
        if (amount1Out > 0) MockERC20(token1).transfer(msg.sender, amount1Out);

        // Get balances after transfer
        uint256 balance0 = MockERC20(token0).balanceOf(address(this));
        uint256 balance1 = MockERC20(token1).balanceOf(address(this));

        // Calculate input amounts
        uint256 amount0In = balance0 > reserve0 - amount0Out ? balance0 - (reserve0 - amount0Out) : 0;
        uint256 amount1In = balance1 > reserve1 - amount1Out ? balance1 - (reserve1 - amount1Out) : 0;

        require(amount0In > 0 || amount1In > 0, "SimplePair: INSUFFICIENT_INPUT_AMOUNT");

        // Verify constant product formula with 0.3% fee
        // balance0 * balance1 >= (reserve0 * reserve1) * 1000^2 / 997^2
        uint256 balance0Adjusted = (balance0 * 1000) - (amount0In * 3);
        uint256 balance1Adjusted = (balance1 * 1000) - (amount1In * 3);
        require(balance0Adjusted * balance1Adjusted >= reserve0 * reserve1 * (1000 ** 2), "SimplePair: K");

        // Update reserves
        _update(balance0, balance1);

        emit Swap(msg.sender, amount0In, amount1In, amount0Out, amount1Out);
    }

    /**
     * @notice Get current reserves
     * @return _reserve0 Reserve of token0
     * @return _reserve1 Reserve of token1
     */
    function getReserves() external view returns (uint256 _reserve0, uint256 _reserve1) {
        _reserve0 = reserve0;
        _reserve1 = reserve1;
    }

    // ============ Internal Functions ============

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

    /**
     * @notice Update reserves
     * @param balance0 New balance of token0
     * @param balance1 New balance of token1
     */
    function _update(uint256 balance0, uint256 balance1) internal {
        reserve0 = balance0;
        reserve1 = balance1;
        emit Sync(reserve0, reserve1);
    }

    /**
     * @notice Square root function using Babylonian method
     * @param y Input value
     * @return z Square root of y
     */
    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    /**
     * @notice Returns the smaller of two numbers
     * @param x First number
     * @param y Second number
     * @return Minimum of x and y
     */
    function _min(uint256 x, uint256 y) internal pure returns (uint256) {
        return x < y ? x : y;
    }
}
