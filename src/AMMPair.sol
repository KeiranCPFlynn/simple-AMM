// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {AMMERC20} from "./AMMERC20.sol";
import {MockERC20} from "./MockERC20.sol";

/**
 * @title AMMPair
 * @notice Professional AMM implementation using constant product formula (x * y = k)
 * @dev Phase 2 - includes reentrancy protection, storage packing, flash swaps, skim/sync
 */
contract AMMPair is AMMERC20 {
    // ============ State Variables ============

    // Minimum liquidity locked forever
    uint256 public constant MINIMUM_LIQUIDITY = 1000;

    // Token addresses
    address public token0;
    address public token1;

    // Reserves (storage packed)
    uint112 private reserve0;
    uint112 private reserve1;
    uint32 private blockTimestampLast;

    // Reentrancy lock
    uint256 private unlocked = 1;

    // ============ Events ============

    event Mint(address indexed sender, uint256 amount0, uint256 amount1, uint256 liquidity);
    event Burn(address indexed sender, uint256 amount0, uint256 amount1, uint256 liquidity);
    event Swap(
        address indexed sender,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out,
        address indexed to
    );
    event Sync(uint112 reserve0, uint112 reserve1);

    // ============ Modifiers ============

    /**
     * @notice Reentrancy guard modifier
     * @dev Prevents reentrancy attacks on state-changing functions
     */
    modifier lock() {
        require(unlocked == 1, "AMMPair: LOCKED");
        unlocked = 0;
        _;
        unlocked = 1;
    }

    // ============ Constructor ============

    /**
     * @notice Initialize the pair with two tokens
     * @param _token0 Address of first token
     * @param _token1 Address of second token
     */
    constructor(address _token0, address _token1) {
        require(_token0 != address(0) && _token1 != address(0), "AMMPair: ZERO_ADDRESS");
        require(_token0 != _token1, "AMMPair: IDENTICAL_ADDRESSES");
        token0 = _token0;
        token1 = _token1;
    }

    // ============ Core AMM Functions ============

    /**
     * @notice Add liquidity to the pool
     * @param amount0 Amount of token0 to add
     * @param amount1 Amount of token1 to add
     * @return liquidity Amount of LP tokens minted
     */
    function addLiquidity(uint256 amount0, uint256 amount1) external lock returns (uint256 liquidity) {
        require(amount0 > 0 && amount1 > 0, "AMMPair: INSUFFICIENT_AMOUNTS");

        // Get current reserves
        (uint112 _reserve0, uint112 _reserve1,) = getReserves();

        // Transfer tokens to this contract
        MockERC20(token0).transferFrom(msg.sender, address(this), amount0);
        MockERC20(token1).transferFrom(msg.sender, address(this), amount1);

        // Get balances
        uint256 balance0 = MockERC20(token0).balanceOf(address(this));
        uint256 balance1 = MockERC20(token1).balanceOf(address(this));

        // Calculate liquidity to mint
        uint256 _totalSupply = totalSupply;
        if (_totalSupply == 0) {
            // First liquidity provider
            liquidity = _sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            _mint(address(0), MINIMUM_LIQUIDITY); // Lock minimum liquidity
        } else {
            // Subsequent liquidity providers get proportional shares
            liquidity = _min((amount0 * _totalSupply) / _reserve0, (amount1 * _totalSupply) / _reserve1);
        }

        require(liquidity > 0, "AMMPair: INSUFFICIENT_LIQUIDITY_MINTED");

        // Mint LP tokens
        _mint(msg.sender, liquidity);

        // Update reserves
        _update(balance0, balance1, _reserve0, _reserve1);

        emit Mint(msg.sender, amount0, amount1, liquidity);
    }

    /**
     * @notice Remove liquidity from the pool
     * @param liquidity Amount of LP tokens to burn
     * @return amount0 Amount of token0 returned
     * @return amount1 Amount of token1 returned
     */
    function removeLiquidity(uint256 liquidity) external lock returns (uint256 amount0, uint256 amount1) {
        require(liquidity > 0, "AMMPair: INSUFFICIENT_LIQUIDITY_BURNED");

        // Get balances
        uint256 balance0 = MockERC20(token0).balanceOf(address(this));
        uint256 balance1 = MockERC20(token1).balanceOf(address(this));

        // Calculate proportional amounts
        uint256 _totalSupply = totalSupply;
        amount0 = (liquidity * balance0) / _totalSupply;
        amount1 = (liquidity * balance1) / _totalSupply;

        require(amount0 > 0 && amount1 > 0, "AMMPair: INSUFFICIENT_LIQUIDITY_BURNED");

        // Burn LP tokens
        _burn(msg.sender, liquidity);

        // Transfer tokens
        MockERC20(token0).transfer(msg.sender, amount0);
        MockERC20(token1).transfer(msg.sender, amount1);

        // Update reserves
        balance0 = MockERC20(token0).balanceOf(address(this));
        balance1 = MockERC20(token1).balanceOf(address(this));

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        _update(balance0, balance1, _reserve0, _reserve1);

        emit Burn(msg.sender, amount0, amount1, liquidity);
    }

    /**
     * @notice Swap tokens using constant product formula
     * @param amount0Out Amount of token0 to receive
     * @param amount1Out Amount of token1 to receive
     * @param to Recipient address
     * @param data Callback data for flash swaps (empty for regular swaps)
     */
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external lock {
        require(amount0Out > 0 || amount1Out > 0, "AMMPair: INSUFFICIENT_OUTPUT_AMOUNT");
        require(to != token0 && to != token1, "AMMPair: INVALID_TO");

        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        require(amount0Out < _reserve0 && amount1Out < _reserve1, "AMMPair: INSUFFICIENT_LIQUIDITY");

        // Optimistically transfer tokens
        if (amount0Out > 0) MockERC20(token0).transfer(to, amount0Out);
        if (amount1Out > 0) MockERC20(token1).transfer(to, amount1Out);

        // Flash swap callback
        if (data.length > 0) {
            IUniswapV2Callee(to).uniswapV2Call(msg.sender, amount0Out, amount1Out, data);
        }

        // Get balances
        uint256 balance0 = MockERC20(token0).balanceOf(address(this));
        uint256 balance1 = MockERC20(token1).balanceOf(address(this));

        // Calculate input amounts
        uint256 amount0In = balance0 > _reserve0 - amount0Out ? balance0 - (_reserve0 - amount0Out) : 0;
        uint256 amount1In = balance1 > _reserve1 - amount1Out ? balance1 - (_reserve1 - amount1Out) : 0;

        require(amount0In > 0 || amount1In > 0, "AMMPair: INSUFFICIENT_INPUT_AMOUNT");

        // Verify constant product formula with 0.3% fee
        {
            uint256 balance0Adjusted = (balance0 * 1000) - (amount0In * 3);
            uint256 balance1Adjusted = (balance1 * 1000) - (amount1In * 3);
            require(
                balance0Adjusted * balance1Adjusted >= uint256(_reserve0) * uint256(_reserve1) * (1000 ** 2),
                "AMMPair: K"
            );
        }

        // Update reserves
        _update(balance0, balance1, _reserve0, _reserve1);

        emit Swap(msg.sender, amount0In, amount1In, amount0Out, amount1Out, to);
    }

    /**
     * @notice Force balances to match reserves
     * @dev Recovers excess tokens sent to the contract
     */
    function skim(address to) external lock {
        address _token0 = token0;
        address _token1 = token1;
        MockERC20(_token0).transfer(to, MockERC20(_token0).balanceOf(address(this)) - reserve0);
        MockERC20(_token1).transfer(to, MockERC20(_token1).balanceOf(address(this)) - reserve1);
    }

    /**
     * @notice Force reserves to match balances
     * @dev Useful for recovering from edge cases
     */
    function sync() external lock {
        (uint112 _reserve0, uint112 _reserve1,) = getReserves();
        _update(
            MockERC20(token0).balanceOf(address(this)),
            MockERC20(token1).balanceOf(address(this)),
            _reserve0,
            _reserve1
        );
    }

    /**
     * @notice Get current reserves
     * @return _reserve0 Reserve of token0
     * @return _reserve1 Reserve of token1
     * @return _blockTimestampLast Last block timestamp
     */
    function getReserves() public view returns (uint112 _reserve0, uint112 _reserve1, uint32 _blockTimestampLast) {
        _reserve0 = reserve0;
        _reserve1 = reserve1;
        _blockTimestampLast = blockTimestampLast;
    }

    // ============ Internal Functions ============

    /**
     * @notice Update reserves and timestamp
     * @param balance0 New balance of token0
     * @param balance1 New balance of token1
     * @param _reserve0 Current reserve of token0
     * @param _reserve1 Current reserve of token1
     */
    function _update(uint256 balance0, uint256 balance1, uint112 _reserve0, uint112 _reserve1) private {
        require(balance0 <= type(uint112).max && balance1 <= type(uint112).max, "AMMPair: OVERFLOW");
        uint32 blockTimestamp = uint32(block.timestamp % 2 ** 32);
        reserve0 = uint112(balance0);
        reserve1 = uint112(balance1);
        blockTimestampLast = blockTimestamp;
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

/**
 * @title IUniswapV2Callee
 * @notice Interface for flash swap callbacks
 */
interface IUniswapV2Callee {
    function uniswapV2Call(address sender, uint256 amount0, uint256 amount1, bytes calldata data) external;
}
