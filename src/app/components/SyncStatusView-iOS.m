#import "SyncStatusView-iOS.h"

#if TARGET_OS_IOS

static CGFloat const TitleRowSpacing = 8;

// The empty files view is a UIContentUnavailableView, which cannot put an
// activity indicator beside its title, so this view borrows its styling to
// look the same when one replaces the other.
static UIContentUnavailableConfiguration *emptyStateStyle(void)
{
    return [UIContentUnavailableConfiguration emptyConfiguration];
}

static UIImageView *makeFolderImageView(void)
{
    UIContentUnavailableImageProperties *properties =
        emptyStateStyle().imageProperties;
    UIImageView *imageView = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:@"folder"]];
    imageView.preferredSymbolConfiguration =
        properties.preferredSymbolConfiguration;
    imageView.tintColor = properties.tintColor;
    return imageView;
}

static UILabel *makeLabel(
    NSString *text, UIContentUnavailableTextProperties *properties
)
{
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = properties.font;
    label.textColor = properties.color;
    label.adjustsFontForContentSizeCategory = YES;
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    return label;
}

static UIStackView *makeStack(
    NSArray<UIView *> *views, UILayoutConstraintAxis axis, CGFloat spacing
)
{
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:views];
    stack.axis = axis;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = spacing;
    return stack;
}

@implementation SyncStatusView {
    UIActivityIndicatorView *_activityIndicator;
    UILabel *_titleLabel;
    UILabel *_descriptionLabel;
    NSLayoutConstraint *_activityIndicatorHeight;
}

- (instancetype)initWithTitle:(NSString *)title
                  description:(NSString *)description;
{
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;

    UIContentUnavailableConfiguration *style = emptyStateStyle();
    _activityIndicator = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _titleLabel = makeLabel(title, style.textProperties);
    _descriptionLabel = makeLabel(description, style.secondaryTextProperties);

    // Centering this row as a whole counts the activity indicator's width
    // along with the title's.
    UIStackView *titleRow = makeStack(
        @[[self makeActivityIndicatorBox], _titleLabel],
        UILayoutConstraintAxisHorizontal,
        TitleRowSpacing
    );
    UIStackView *text = makeStack(
        @[titleRow, _descriptionLabel],
        UILayoutConstraintAxisVertical,
        style.textToSecondaryTextPadding
    );
    UIStackView *content = makeStack(
        @[makeFolderImageView(), text],
        UILayoutConstraintAxisVertical,
        style.imageToTextPadding
    );
    [self center:content];
    [self sizeActivityIndicatorToTitleFont];
    [self registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class]
                       withAction:@selector(sizeActivityIndicatorToTitleFont)];

    return self;
}

- (NSString *)descriptionText;
{
    return _descriptionLabel.text ?: @"";
}

- (void)setDescriptionText:(NSString *)descriptionText;
{
    _descriptionLabel.text = descriptionText;
}

- (void)center:(UIView *)content;
{
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:content];
    UILayoutGuide *margins = self.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [content.centerXAnchor constraintEqualToAnchor:margins.centerXAnchor],
        [content.centerYAnchor constraintEqualToAnchor:margins.centerYAnchor],
        [content.leadingAnchor
            constraintGreaterThanOrEqualToAnchor:margins.leadingAnchor],
        [content.trailingAnchor
            constraintLessThanOrEqualToAnchor:margins.trailingAnchor],
    ]];
}

// An activity indicator only comes in fixed sizes, so it is scaled to the
// title's font height inside a box of that size, because a transform does
// not change the size that Auto Layout sees.
- (UIView *)makeActivityIndicatorBox;
{
    UIView *box = [[UIView alloc] init];
    _activityIndicator.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:_activityIndicator];
    _activityIndicatorHeight = [box.heightAnchor constraintEqualToConstant:0];
    [NSLayoutConstraint activateConstraints:@[
        _activityIndicatorHeight,
        [box.widthAnchor constraintEqualToAnchor:box.heightAnchor],
        [_activityIndicator.centerXAnchor
            constraintEqualToAnchor:box.centerXAnchor],
        [_activityIndicator.centerYAnchor
            constraintEqualToAnchor:box.centerYAnchor],
    ]];
    return box;
}

- (void)sizeActivityIndicatorToTitleFont;
{
    CGFloat fontHeight = _titleLabel.font.lineHeight;
    CGFloat scale = fontHeight / _activityIndicator.intrinsicContentSize.height;
    _activityIndicator.transform = CGAffineTransformMakeScale(scale, scale);
    _activityIndicatorHeight.constant = fontHeight;
}

// An activity indicator stops animating when it leaves its window.
- (void)didMoveToWindow;
{
    [super didMoveToWindow];
    if (self.window) {
        [_activityIndicator startAnimating];
    }
}

@end
#endif
