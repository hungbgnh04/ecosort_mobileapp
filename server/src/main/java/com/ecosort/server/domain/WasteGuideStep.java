package com.ecosort.server.domain;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "waste_guide_steps")
public class WasteGuideStep {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "guide_id", nullable = false)
    private WasteGuide guide;

    @Column(name = "step_order", nullable = false)
    private Integer order;

    @Column(nullable = false)
    private String title;

    @Column(nullable = false, columnDefinition = "nvarchar(max)")
    private String body;

    @Column(nullable = false)
    private Integer points = 1;

    @Column(name = "icon_name", length = 100)
    private String iconName;

    @Column(name = "image_asset", length = 1000)
    private String imageAsset;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();

    public Long getId() { return id; }
    public WasteGuide getGuide() { return guide; }
    public void setGuide(WasteGuide guide) { this.guide = guide; }
    public Integer getOrder() { return order; }
    public void setOrder(Integer order) { this.order = order; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getBody() { return body; }
    public void setBody(String body) { this.body = body; }
    public Integer getPoints() { return points; }
    public void setPoints(Integer points) { this.points = points; }
    public String getIconName() { return iconName; }
    public void setIconName(String iconName) { this.iconName = iconName; }
    public String getImageAsset() { return imageAsset; }
    public void setImageAsset(String imageAsset) { this.imageAsset = imageAsset; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
