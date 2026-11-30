package com.ecosort.server.domain;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "waste_categories")
public class WasteCategory {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "category_key", nullable = false, unique = true, length = 100)
    private String key;

    @Column(nullable = false)
    private String label;

    @Column(length = 1000)
    private String description;

    @Column(name = "bin_label", length = 255)
    private String binLabel;

    @Column(nullable = false)
    private Boolean recyclable = false;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt = LocalDateTime.now();

    public Long getId() { return id; }
    public String getKey() { return key; }
    public void setKey(String key) { this.key = key; }
    public String getLabel() { return label; }
    public void setLabel(String label) { this.label = label; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getBinLabel() { return binLabel; }
    public void setBinLabel(String binLabel) { this.binLabel = binLabel; }
    public Boolean getRecyclable() { return recyclable; }
    public void setRecyclable(Boolean recyclable) { this.recyclable = recyclable; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void touch() { this.updatedAt = LocalDateTime.now(); }
}
