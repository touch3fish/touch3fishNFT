// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC721Receiver} from "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/// @title touch3fishNFTAuction
/// @notice UUPS 拍卖市场。管理员开启拍卖，用户可用 ETH 或该场拍卖指定的 ERC20 出价。
///         出价通过 Chainlink 换成美元后比较，被超过的资金会立即退回。
contract touch3fishNFTAuction is Initializable, UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuard, IERC721Receiver {
    using SafeERC20 for IERC20;

    uint8 internal constant USD_DECIMALS = 8;
    uint256 internal constant BPS_DENOMINATOR = 10_000;

    struct Auction {
        bool end;
        IERC721 nft;
        uint256 nftId;
        address payable seller;
        uint256 startingTime;
        address highestBidder;
        uint256 startingPriceInDollar;
        uint256 duration;
        IERC20 paymentToken;
        uint256 highestBid;
        uint256 highestBidInDollar;
        address highestBidToken;
    }

    address public admin;
    uint256 public auctionId;
    mapping(uint256 => Auction) public auctions;
    mapping(address => address) public tokenToOracle;
    address public feeRecipient;
    uint256 public feeTier1Usd;
    uint256 public feeTier2Usd;
    uint256 public feeBpsLow;
    uint256 public feeBpsMid;
    uint256 public feeBpsHigh;
    uint256 public maxPriceAge;

    event StartBid(uint256 indexed auctionId);
    event Bid(address indexed sender, uint256 amount);
    event EndBid(uint256 indexed auctionId);
    event Settled(uint256 indexed auctionId, address indexed winner, uint256 sellerAmount, uint256 feeAmount);
    event TokenOracleUpdated(address indexed token, address indexed oracle);

    error NotAdmin();
    error InvalidAdmin();
    error InvalidNft();
    error InvalidDuration();
    error InvalidPaymentToken();
    error InvalidStartPrice();
    error InvalidBid();
    error AmountMismatch();
    error AuctionNotStarted();
    error AuctionEnded();
    error AuctionStillActive();
    error InvalidStartingPrice();
    error InvalidHighestBid();
    error FeedNotSet();
    error InvalidPrice();
    error StalePrice();
    error ZeroAddress();
    error TransferFailed();

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address admin_) external initializer {
        if (admin_ == address(0)) revert InvalidAdmin();
        __Ownable_init(admin_);

        admin = admin_;
        feeRecipient = admin_;
        feeTier1Usd = 100 * 10 ** USD_DECIMALS;
        feeTier2Usd = 1000 * 10 ** USD_DECIMALS;
        feeBpsLow = 250;
        feeBpsMid = 200;
        feeBpsHigh = 150;
        maxPriceAge = 1 days;
    }

    function setAdmin(address admin_) external onlyOwner {
        if (admin_ == address(0)) revert InvalidAdmin();
        admin = admin_;
    }

    function setTokenOracle(address token, address oracle) external onlyOwner {
        if (oracle == address(0)) revert ZeroAddress();
        tokenToOracle[token] = oracle;
        emit TokenOracleUpdated(token, oracle);
    }

    function setFeeRecipient(address recipient) external onlyOwner {
        if (recipient == address(0)) revert ZeroAddress();
        feeRecipient = recipient;
    }

    function setFeeParams(uint256 tier1Usd, uint256 tier2Usd, uint256 bpsLow, uint256 bpsMid, uint256 bpsHigh)
        external
        onlyOwner
    {
        feeTier1Usd = tier1Usd;
        feeTier2Usd = tier2Usd;
        feeBpsLow = bpsLow;
        feeBpsMid = bpsMid;
        feeBpsHigh = bpsHigh;
    }

    function setMaxPriceAge(uint256 maxAge) external onlyOwner {
        maxPriceAge = maxAge;
    }

    /// @notice 管理员上架卖家的 NFT，卖家需要先授权本合约。
    function start(
        address seller,
        uint256 nftId,
        address nft,
        uint256 startingPriceInDollar,
        uint256 duration,
        address paymentToken
    ) external onlyAdmin {
        if (seller == address(0) || nft == address(0)) revert InvalidNft();
        if (duration < _minDuration()) revert InvalidDuration();
        if (startingPriceInDollar == 0) revert InvalidStartPrice();
        if (paymentToken == address(0) || tokenToOracle[paymentToken] == address(0)) revert InvalidPaymentToken();
        if (tokenToOracle[address(0)] == address(0)) revert FeedNotSet();

        IERC721(nft).transferFrom(seller, address(this), nftId);

        uint256 currentId = auctionId;
        auctions[currentId] = Auction({
            end: false,
            nft: IERC721(nft),
            nftId: nftId,
            seller: payable(seller),
            startingTime: block.timestamp,
            highestBidder: address(0),
            startingPriceInDollar: startingPriceInDollar * 10 ** USD_DECIMALS,
            duration: duration,
            paymentToken: IERC20(paymentToken),
            highestBid: 0,
            highestBidInDollar: 0,
            highestBidToken: address(0)
        });
        auctionId = currentId + 1;
        emit StartBid(currentId);
    }

    /// @notice 使用 ETH（`msg.value`）或该场拍卖的 ERC20 出价，`amount` 必须与实际支付金额一致。
    function bid(uint256 auctionId_, uint256 amount) external payable nonReentrant {
        Auction storage auction = auctions[auctionId_];
        if (auction.startingTime == 0) revert AuctionNotStarted();
        if (auction.end || isEnded(auctionId_)) revert AuctionEnded();

        uint256 bidPrice;
        address bidToken;
        bool isEthBid = msg.value > 0;

        if (isEthBid) {
            if (amount != msg.value) revert AmountMismatch();
            bidToken = address(0);
            bidPrice = _convertToUsd(address(0), msg.value, 18);
        } else {
            if (amount == 0) revert InvalidBid();
            bidToken = address(auction.paymentToken);
            uint8 tokenDecimals = IERC20Metadata(bidToken).decimals();
            bidPrice = _convertToUsd(bidToken, amount, tokenDecimals);
            auction.paymentToken.safeTransferFrom(msg.sender, address(this), amount);
        }

        if (auction.startingPriceInDollar >= bidPrice) revert InvalidStartingPrice();
        if (auction.highestBidInDollar >= bidPrice) revert InvalidHighestBid();

        if (auction.highestBidder != address(0) && auction.highestBid > 0) {
            _refund(auction.highestBidder, auction.highestBidToken, auction.highestBid);
        }

        auction.highestBidder = msg.sender;
        auction.highestBid = amount;
        auction.highestBidInDollar = bidPrice;
        auction.highestBidToken = bidToken;
        emit Bid(msg.sender, amount);
    }

    function isEnded(uint256 auctionId_) public view returns (bool) {
        Auction storage auction = auctions[auctionId_];
        return auction.startingTime > 0 && block.timestamp >= auction.startingTime + auction.duration;
    }

    /// @notice 任何人都可以结算已到期的拍卖。
    function end(uint256 auctionId_) external nonReentrant {
        Auction storage auction = auctions[auctionId_];
        if (auction.startingTime == 0) revert AuctionNotStarted();
        if (auction.end) revert AuctionEnded();
        if (!isEnded(auctionId_)) revert AuctionStillActive();

        auction.end = true;

        if (auction.highestBidder == address(0)) {
            auction.nft.safeTransferFrom(address(this), auction.seller, auction.nftId);
        } else {
            auction.nft.safeTransferFrom(address(this), auction.highestBidder, auction.nftId);
            uint256 feeBps = previewFeeBps(auction.highestBidInDollar);
            uint256 feeAmount = (auction.highestBid * feeBps) / BPS_DENOMINATOR;
            uint256 sellerAmount = auction.highestBid - feeAmount;

            if (auction.highestBidToken == address(0)) {
                if (feeAmount > 0) _sendEth(payable(feeRecipient), feeAmount);
                _sendEth(auction.seller, sellerAmount);
            } else {
                IERC20 token = IERC20(auction.highestBidToken);
                if (feeAmount > 0) token.safeTransfer(feeRecipient, feeAmount);
                token.safeTransfer(auction.seller, sellerAmount);
            }
            emit Settled(auctionId_, auction.highestBidder, sellerAmount, feeAmount);
        }

        emit EndBid(auctionId_);
    }

    function getPriceInDollar(address token) public view returns (uint256) {
        return _readFeed(tokenToOracle[token]);
    }

    function getHighestBidUsd(uint256 auctionId_) external view returns (uint256) {
        return auctions[auctionId_].highestBidInDollar;
    }

    function previewFeeBps(uint256 usdAmount) public view returns (uint256) {
        if (usdAmount < feeTier1Usd) return feeBpsLow;
        if (usdAmount <= feeTier2Usd) return feeBpsMid;
        return feeBpsHigh;
    }

    function previewFee(uint256 paymentAmount, uint256 usdAmount) external view returns (uint256) {
        return (paymentAmount * previewFeeBps(usdAmount)) / BPS_DENOMINATOR;
    }

    function getVersion() public pure virtual returns (string memory) {
        return "touch3fishNFTAuctionV1";
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure override returns (bytes4) {
        return IERC721Receiver.onERC721Received.selector;
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}

    function _minDuration() internal pure virtual returns (uint256) {
        return 30;
    }

    function _convertToUsd(address token, uint256 amount, uint8 amountDecimals) internal view returns (uint256) {
        address feed = tokenToOracle[token];
        uint256 price = _readFeed(feed);
        uint8 priceDecimals = _priceDecimals(feed);
        return _toUsd(amount, amountDecimals, price, priceDecimals);
    }

    function _priceDecimals(address) internal view virtual returns (uint8) {
        return USD_DECIMALS;
    }

    function _readFeed(address feed) internal view returns (uint256) {
        if (feed == address(0)) revert FeedNotSet();
        (, int256 answer,, uint256 updatedAt,) = AggregatorV3Interface(feed).latestRoundData();
        if (answer <= 0) revert InvalidPrice();
        if (block.timestamp - updatedAt > maxPriceAge) revert StalePrice();
        return uint256(answer);
    }

    function _toUsd(uint256 amount, uint8 amountDecimals, uint256 price, uint8 priceDecimals)
        internal
        pure
        virtual
        returns (uint256)
    {
        uint256 usd = (amount * price) / (10 ** uint256(amountDecimals));
        if (priceDecimals > USD_DECIMALS) {
            usd /= 10 ** uint256(priceDecimals - USD_DECIMALS);
        } else if (priceDecimals < USD_DECIMALS) {
            usd *= 10 ** uint256(USD_DECIMALS - priceDecimals);
        }
        return usd;
    }

    function _refund(address bidder, address token, uint256 amount) internal {
        if (token == address(0)) {
            _sendEth(payable(bidder), amount);
        } else {
            IERC20(token).safeTransfer(bidder, amount);
        }
    }

    function _sendEth(address payable to, uint256 amount) internal {
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
